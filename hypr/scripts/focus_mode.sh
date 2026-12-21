#!/bin/bash

STATE_FILE="/tmp/hypr_focus_mode"

GAPS_IN=2
GAPS_OUT=2
BORDER=1

if [ -f "$STATE_FILE" ]; then
    # Restore normal layout
    hyprctl eval "hl.config({ general = { gaps_in = $GAPS_IN, gaps_out = $GAPS_OUT, border_size = $BORDER } })"

    # themer: with a theme active, go back to its gaps and borders instead
    THEME="$HOME/.config/themer/current/hyprland.lua"
    [ -f "$THEME" ] && hyprctl eval "dofile('$THEME')"

    # show waybar
    pkill -SIGUSR1 waybar

    rm "$STATE_FILE"
else
    # Enable focus mode
    hyprctl eval "hl.config({ general = { gaps_in = 0, gaps_out = 0, border_size = 0 } })"

    # hide waybar
    pkill -SIGUSR1 waybar

    touch "$STATE_FILE"
fi
