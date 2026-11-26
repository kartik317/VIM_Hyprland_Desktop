#!/bin/bash

OPEN_SOUND="$HOME/.config/hypr/sounds/window_open.wav"
CLOSE_SOUND="$HOME/.config/hypr/sounds/window_closing.wav"
WORKSPACE_SOUND="$HOME/.config/hypr/sounds/workspace.wav"
SETTINGS_FILE="$HOME/.config/quickshell/settings.json"

socat -U - UNIX-CONNECT:"$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock" | while read -r line; do
    # Check if soundEnabled is explicitly set to false
    if [ -f "$SETTINGS_FILE" ] && command -v jq &> /dev/null; then
        if [ "$(jq -r '.soundEnabled' "$SETTINGS_FILE")" = "false" ]; then
            continue
        fi
    fi

    if [[ "$line" =~ ^openwindow\>\> ]]; then
        pw-play "$OPEN_SOUND" &
    elif [[ "$line" =~ ^closewindow\>\> ]]; then
        pw-play "$CLOSE_SOUND" &
    elif [[ "$line" =~ ^workspace(v2)?\>\> ]]; then
        pw-play "$WORKSPACE_SOUND" &
    fi
done
