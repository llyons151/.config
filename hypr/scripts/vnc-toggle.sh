#!/bin/bash
# Toggle wayvnc on/off. Bound to SUPER+SHIFT+V.
# "Phone mode": while VNC is on, the laptop panel drops to 1280x720@60 so each
# frame is 2.25x smaller (remote access goes through a Tailscale relay, which is
# bandwidth-limited). Turning VNC off restores 1920x1080@165.
notify() {
    command -v notify-send >/dev/null && notify-send -t 4000 "wayvnc" "$1" 2>/dev/null
    echo "$1"
}
panel() { hyprctl eval "hl.monitor({ output = \"eDP-2\", mode = \"$1\", position = \"1920x0\", scale = 1 })" >/dev/null; }

if pgrep -x wayvnc >/dev/null; then
    pkill -x wayvnc
    panel "1920x1080@165"
    notify "Stopped. Port 5900 closed. Display back to 1080p."
else
    panel "1280x720@60"
    sleep 0.5
    ip=$(ip route get 1.1.1.1 2>/dev/null | grep -oP 'src \K[0-9.]+' | head -1)
    wayvnc --gpu --max-fps=30 >/tmp/wayvnc.log 2>&1 &
    sleep 1
    if pgrep -x wayvnc >/dev/null; then
        notify "Listening on ${ip:-unknown}:5900 (phone mode 720p)"
    else
        panel "1920x1080@165"
        notify "Failed to start - see /tmp/wayvnc.log"
    fi
fi
