# ── config ────────────────────────────────────────────────────────────
load_config() {
    local profile="${1:-default}"
    local cfg=""
    if [[ -f "$SCRIPT_DIR/config.ini" ]]; then cfg="$SCRIPT_DIR/config.ini"
    elif [[ -f "$HOME/.config/scrcpy-multi/config.ini" ]]; then cfg="$HOME/.config/scrcpy-multi/config.ini"
    else return 0; fi

    local current_section="" key value
    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        key=$(echo "$key" | xargs); value=$(echo "$value" | xargs)
        [[ -z "$key" || "$key" =~ ^# ]] && continue
        if [[ "$key" =~ ^\[(.*)\]$ ]]; then current_section="${BASH_REMATCH[1]}"; continue; fi

        if [[ "$current_section" == "$profile" ]]; then
            case "$key" in
                audio)         SCRCPY_AUDIO="$value" ;;
                audio_source)  SCRCPY_AUDIO_SOURCE="$value" ;;
                max_size)      SCRCPY_MAX_SIZE="$value" ;;
                bitrate)       SCRCPY_BITRATE="$value" ;;
                max_fps)       SCRCPY_MAX_FPS="$value" ;;
                codec)         SCRCPY_CODEC="$value" ;;
                record)        RECORD_PATH="$value" ;;
                grid)          SCRCPY_GRID="$value" ;;
                reconnect)     SCRCPY_RECONNECT="$value" ;;
                notify)        SCRCPY_NOTIFY="$value" ;;
                scrcpy_args)   SCRCPY_EXTRA_ARGS="$value" ;;
                logs)          PRINT_LOGS="$value" ;;
                only)          ONLY_PATTERN="$value" ;;
                keyboard)      SCRCPY_KEYBOARD="$value" ;;
                hwdec)         SCRCPY_HWDEC="$value" ;;
                auto_bitrate)  AUTO_BITRATE="$value" ;; # <-- ДОБАВИЛИ
                turbo)         TURBO_MODE="$value" ;;    # <-- ДОБАВИЛИ
            esac
        fi
    done < "$cfg"
}
