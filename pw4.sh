#!/bin/sh
# Download the PW4 ZIP from run 51601174970. Use from KindleOS with sh.
# No credentials, remounts or powerd changes. Installation is a separate action.
set -eu
umask 077
base=/mnt/us
work=$base/.pw4-17773973372
log=/tmp/pw4-download.log
lock=/tmp/pw4-download.lock
total=430343968
step=16777216
digest=ed54a9955f13b2c78ea57cbc5a903d07ee3d14ca468c765538012e728d199fcc
src=https://nightly.link/yethinnanchu/kindle-cyberdeck/actions/runs/51601174970/alpine.zip.zip
alt=https://nightly.link/yethinnanchu/kindle-cyberdeck/actions/artifacts/17773973372.zip
die() { echo "STOP - $*" >&2; exit 1; }
space() { df -k "$base" | awk -v need="$1" 'END {exit !($4+0 >= need)}' || die 'Low free space'; }
bytes() { if [ -f "$1" ]; then ls -ln "$1" | awk '{print $5}'; else echo 0; fi; }
check() {
  [ "$(bytes "$1")" -eq "$total" ] &&
    [ "$(sha256sum "$1" | awk '{print $1}')" = "$digest" ]
}
fetch() {
  curl -q -fsSL --proto '=https' --connect-timeout 20 --speed-time 45 --speed-limit 128 "$@"
}
# One worker per lane. Only completed, validated ranges count at restart.
lane() (
  i=$1
  while [ "$((i*step))" -lt "$total" ]; do
    start=$((i*step))
    end=$((start+step-1))
    if [ "$end" -ge "$total" ]; then end=$((total-1)); fi
    need=$((end-start+1))
    if [ "$(bytes "p$i")" -ne "$need" ]; then
      ok=no
      for delay in 0 3 8 15 30 60 60 60; do
        if [ "$delay" != 0 ]; then echo "Retrying part $((i+1)) in $delay s"; sleep "$delay"; fi
        code=$(fetch -r "$start-$end" --max-filesize "$need" -o "tmp$i" -w '%{http_code}' "$url") || continue
        if [ "$code" = 206 ] && [ "$(bytes "tmp$i")" -eq "$need" ]; then
          mv "tmp$i" "p$i"
          ok=yes
          echo "Saved part $((i+1)) of $count"
          break
        fi
      done
      [ "$ok" = yes ] || die "Part $((i+1)) incomplete. Run again to resume."
    fi
    i=$((i+4))
  done
)
get_zip() {
  [ ! -e "$base/alpine.zip" ] || {
    check "$base/alpine.zip" || die 'Existing alpine.zip differs. Kept it untouched.'
    echo "VERIFIED - already downloaded"; return 0
  }
  [ ! -e "$base/pwweb" ] || die 'Existing pwweb folder. Check it before downloading again.'
  space 1000000
  mkdir -p "$work"
  [ ! -L "$work" ] || die 'Unexpected download path'
  cd "$work"
  count=$(((total+step-1)/step))
  mode=none
  for url in "$src" "$alt"; do
    code=$(fetch -r 0-4095 --max-filesize 4096 -o probe -w '%{http_code}' "$url") || :
    if [ "$code" = 206 ] && [ "$(bytes probe)" -eq 4096 ]; then mode=split; break; fi
    if [ "$code" = 200 ]; then mode=single; break; fi
  done
  rm -f probe
  case "$mode" in
    split)
      echo "Downloading $count parts with four connections"
      workers=
      for n in 0 1 2 3; do lane "$n" & workers="$workers $!"; done
      bad=0
      for pid in $workers; do wait "$pid" || bad=1; done
      [ "$bad" = 0 ] || die 'Download paused. Finished parts saved.'
      echo 'Joining parts and checking SHA-256'
      i=0
      while [ "$i" -lt "$count" ]; do
        cat "p$i" || die 'Join failed'
        i=$((i+1))
      done > joined
      result=joined ;;
    single)
      echo 'Range requests unavailable. Trying a single connection.'
      fetch --max-filesize "$total" -o single "$url" || die 'Single download failed. Run again.'
      result=single ;;
    *) die 'Cannot reach this public build. Check Wi-Fi, certificate errors and artifact expiry.' ;;
  esac
  check "$result" || die 'Checksum mismatch. Nothing installed. Do not extract.'
  [ ! -e "$base/alpine.zip" ] || die 'Destination appeared. Refusing overwrite.'
  mv "$result" "$base/alpine.zip"
  i=0
  while [ "$i" -lt "$count" ]; do
    rm -f "p$i" "tmp$i"
    i=$((i+1))
  done
  rm -f joined single
  cd "$base"
  rmdir "$work" 2>/dev/null || :
  echo 'VERIFIED - /mnt/us/alpine.zip is ready.'
}
# The viewer never owns a network connection. Only the worker writes data.
snapshot() {
  if [ -f "$base/alpine.zip" ]; then
    bytes "$base/alpine.zip"
  else
    ls -ln "$work"/p[0-9]* "$work"/tmp[0-9]* "$work"/single 2>/dev/null |
      awk '{sum+=$5} END{print sum+0}'
  fi
}
watch_progress() {
  trap 'exit 0' INT TERM
  if [ ! -f "$log" ]; then echo 'No download log yet.'; return 0; fi
  prev=$(snapshot)
  then_s=$(date +%s)
  while [ -d "$lock" ]; do
    now=$(date +%s)
    have=$(snapshot)
    printf '\033[2J\033[H'
    echo 'PW4  /  Alpine download'
    awk -v n="$have" -v t="$total" -v last="$prev" -v secs="$((now-then_s))" 'BEGIN {
      if(n>t) n=t
      printf "%.1f / %.1f MiB   %.1f%%\n", n/1048576, t/1048576, 100*n/t
      if(secs>0 && n>=last) printf "%.2f MiB/s\n", (n-last)/secs/1048576
    }'
    echo
    tail -n 4 "$log" | cut -c 1-78
    echo
    echo 'Ctrl+C closes this view only.'
    echo 'Reopen with sh /tmp/pw4.sh watch'
    prev=$have
    then_s=$now
    sleep 3
  done
  echo
  tail -n 5 "$log"
  if tail -n 1 "$log" | grep -q '^VERIFIED'; then
    echo 'Next: sh /tmp/pw4.sh install'
  else
    echo 'To retry, run sh /tmp/pw4.sh'
  fi
}
cd "$base" || exit 1
case "${1:-start}" in
  start)
    if [ -d "$lock" ]; then watch_progress; exit 0; fi
    case "$0" in /*) ;; *) die 'Use the absolute script path.' ;; esac
    tool=trap
    if command -v setsid >/dev/null 2>&1; then tool=setsid
    elif command -v nohup >/dev/null 2>&1; then tool=nohup
    fi
    echo "Starting background transfer ($tool)."
    (trap '' HUP
     if [ "$tool" = setsid ]; then exec setsid sh "$0" worker; fi
     if [ "$tool" = nohup ]; then exec nohup sh "$0" worker; fi
     exec sh "$0" worker) </dev/null >>"$log" 2>&1 &
    sleep 1
    watch_progress ;;
  watch) watch_progress ;;
  status) tail -n 6 "$log" ;;
  worker)
    mkdir "$lock" 2>/dev/null || die 'Already running'
    trap 'rmdir "$lock" 2>/dev/null || :' EXIT
    : > "$log"
    echo 'Starting PW4 download'
    get_zip ;;
  install)
    [ ! -d "$lock" ] || die 'Download still running.'
    [ ! -e pwweb ] || die 'Existing pwweb folder. Refusing overwrite.'
    check alpine.zip || die 'Missing or incorrect ZIP. Nothing installed.'
    space 4140000
    mkdir pwweb && cd pwweb || die 'Cannot create pwweb.'
    unzip -q ../alpine.zip || die 'Extraction failed. ZIP kept.'
    sh install.sh || die 'File checks failed. ZIP kept.'
    echo 'In Alpine run passwd alpine then exit.'
    sh deck shell || die 'Shell or unmount failed. ZIP kept.'
    rm -f ../alpine.zip install.sh
    sync
    df -h "$base"
    echo 'Setup complete. From KTerm run sh /mnt/us/pwweb/deck safe' ;;
  *) die 'Usage: sh /tmp/pw4.sh [start|watch|status|install]' ;;
esac
