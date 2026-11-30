# ── config ────────────────────────────────────────────────────────────
# Парсер INI-файлов на чистом Bash.
# Принимает имя профиля и применяет переменные.
load_config() {
    local profile="${1:-default}"
    local cfg=""

    # 1. Ищем в папке проекта (там же, где лежит сам скрипт)
    if [[ -f "$SCRIPT_DIR/config.ini" ]]; then
        cfg="$SCRIPT_DIR/config.ini"
    # 2. Если нет — ищем в домашней папке пользователя
    elif [[ -f "$HOME/.config/scrcpy-multi/config.ini" ]]; then
        cfg="$HOME/.config/scrcpy-multi/config.ini"
    else
        # Если конфига вообще нет, просто выходим (будут использоваться дефолты)
        return 0
    fi

    local current_section=""
    local key value

    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        # Убираем пробелы по краям
        key=$(echo "$key" | xargs)
        value=$(echo "$value" | xargs)

        # Пропускаем пустые строки и комменты
        [[ -z "$key" || "$key" =~ ^# ]] && continue

        # Проверяем, не сменилась ли секция [name]
        if [[ "$key" =~ ^\[(.*)\]$ ]]; then
            current_section="${BASH_REMATCH[1]}"
            continue
        fi

        # Если мы в нужной секции, применяем настройку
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
            esac
        fi
    done < "$cfg"
}
