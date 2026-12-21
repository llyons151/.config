#!/bin/bash
# Waybar module for Opensky.
#   opensky.sh          -> stream status JSON (Waybar "exec")
#   opensky.sh toggle   -> open the dropdown, or close it (also stops a running task)
#   opensky.sh stop     -> stop the current task and hide
LAUNCH="$HOME/.local/bin/opensky"

state() {
  if ! pgrep -f 'opensky/squashfs-root/opensky|mount_[Oo]pensk' >/dev/null; then echo off; return; fi
  local titles; titles=$(hyprctl clients -j 2>/dev/null | grep -o '"title": "Opensky[^"]*"')
  if   grep -q 'Opensky Overlay' <<<"$titles"; then echo active
  elif grep -q '"Opensky"'       <<<"$titles"; then echo open
  else echo idle; fi
}

case "$1" in
  toggle)
    case "$(state)" in
      open|active) "$LAUNCH" --stop ;;
      *) setsid -f "$LAUNCH" >/dev/null 2>&1 ;;
    esac; exit ;;
  stop) "$LAUNCH" --stop; exit ;;
esac

last=""
while :; do
  s=$(state)
  if [[ $s != "$last" ]]; then
    case $s in
      off)    t="󰚩";        tip="Opensky is off · click to start" ;;
      idle)   t="󰚩";        tip="Opensky · click to ask" ;;
      open)   t="󰚩 ask";    tip="Opensky is open · click to close" ;;
      active) t="󰚩 working"; tip="Opensky is working · click to stop" ;;
    esac
    printf '{"text":"%s","class":"%s","tooltip":"%s"}\n' "$t" "$s" "$tip"
    last=$s
  fi
  sleep 0.5
done
