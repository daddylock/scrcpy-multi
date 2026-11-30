# ── config ────────────────────────────────────────────────────────────
load_config() {
    local cfg="$HOME/.config/scrcpy-multi/config.conf"
    [[ -f "$cfg" ]] || return 0

    while IFS='=' read -r key value; do
        # Пропускаем комменты и пустые строки
        [[ "$key" =~ ^# ]] && continue
        [[ -z "$key" || -z "$value" ]] && continue
        # Убираем пробелы
        key=$(echo "$key" | tr -d ' ')
        value=$(echo "$value" | sed 's/^ *//;s/ *$//')
        
        # Маппинг ключей конфига в переменные окружения
        case "$key" in
            audio)         export SCRCPY_AUDIO="$value" ;;
            audio_source)  export SCRCPY_AUDIO_SOURCE="$value" ;;
            max_fps)       export SCRCPY_MAX_FPS="$value" ;;
            codec)         export SCRCPY_CODEC="$value" ;;
            bitrate)       export SCRCPY_BITRATE="$value" ;;
            max_size)      export SCRCPY_MAX_SIZE="$value" ;;
            reconnect)     export SCRCPY_RECONNECT="$value" ;;
            grid)          export SCRCPY_GRID="$value" ;;
            notify)        export SCRCPY_NOTIFY="$value" ;;
        esac
    done < "$cfg"
}