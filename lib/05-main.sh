# ── main ──────────────────────────────────────────────────────────────
main() {
    export AUTO_BITRATE="${AUTO_BITRATE:-1}"

    if [[ $# -eq 0 ]]; then
        do_tui
        exit $EXIT_OK
    fi

    local active_profile="default"
    local only_pat=""; local exclude_pat=""
    declare -gA PER_DEVICE_ARGS=()
    declare -ga TARGETS=()

    local -a raw_args=("$@")
    local -a filtered_args=()
    local i=0

    while (( i < ${#raw_args[@]} )); do
        if [[ "${raw_args[$i]}" == "--profile" ]]; then
            active_profile="${raw_args[$((i+1))]:-default}"; i=$((i+2))
        else i=$((i+1)); fi
    done
    load_config "$active_profile"

    i=0
    while (( i < ${#raw_args[@]} )); do
        case "${raw_args[$i]}" in
            --profile)      i=$((i+2)) ;;
            --turbo)        TURBO_MODE=1; i=$((i+1)) ;;
            --auto-bitrate) AUTO_BITRATE=1; i=$((i+1)) ;;
            --no-auto-bitrate) AUTO_BITRATE=0; i=$((i+1)) ;;
            --audio)        SCRCPY_AUDIO=1; i=$((i+1)) ;;
            --no-audio)     SCRCPY_AUDIO=0; i=$((i+1)) ;;
            --audio-source) SCRCPY_AUDIO_SOURCE="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --keyboard)     SCRCPY_KEYBOARD="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --hwdec)        SCRCPY_HWDEC="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --fps)          PRINT_FPS=1; i=$((i+1)) ;;
            --grid)         SCRCPY_GRID=1; i=$((i+1)) ;;
            --reconnect)    SCRCPY_RECONNECT=1; i=$((i+1)) ;;
            --notify)       SCRCPY_NOTIFY=1; i=$((i+1)) ;;
            --record)       RECORD_PATH="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --only)         only_pat="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --exclude)      exclude_pat="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --screenshot)   SCREENSHOT_DIR="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --paste-clip)   PASTE_CLIP=1; i=$((i+1)) ;;
            --paste-text)   PASTE_TEXT=1; i=$((i+1)) ;;
            --purge-deps)   PURGE_DEPS=1; i=$((i+1)) ;;
            --push-file)    PUSH_FILE="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --pull-file)    PULL_FILE="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --install-apk)  APK_PATH="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --scrcpy-args=*) SCRCPY_EXTRA_ARGS="${raw_args[$i]#*=}"; i=$((i+1)) ;;
            --scrcpy-args)   SCRCPY_EXTRA_ARGS="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --per-device)   
                local pair="${raw_args[$((i+1))]:-}"; local serial="${pair%%=*}"; local args="${pair#*=}"
                if [[ -n "$serial" && -n "$args" ]]; then PER_DEVICE_ARGS["$serial"]="$args"; fi
                i=$((i+2)) ;;
            *)              filtered_args+=("${raw_args[$i]}"); i=$((i+1)) ;;
        esac
    done
    set -- "${filtered_args[@]}"

    case "${1:-}" in
        -h|--help)    usage; exit $EXIT_OK ;;
        -v|--version) printf '%s %s\n' "$SELF" "$VERSION"; exit $EXIT_OK ;;
        --install)    do_install; exit $EXIT_OK ;;
        --doctor)     do_doctor; exit $EXIT_OK ;;
        --list)       do_list; exit $EXIT_OK ;;
        --status)     do_status; exit $EXIT_OK ;;
        --monitor)    do_monitor; exit $EXIT_OK ;;
        --clean)      do_clean; exit $EXIT_OK ;;
        --tui)        do_tui; exit $EXIT_OK ;;
        --forget)     need adb; do_forget; exit $EXIT_OK ;;
        --purge-deps) do_purge_deps; exit $EXIT_OK ;;
        --pair)       need adb; adb start-server &>/dev/null || true; do_pair; exit $EXIT_OK ;;
        --pair-qr)    need adb; do_pair_qr; exit $EXIT_OK ;;
        --connect)    shift; need adb; do_connect "${1:-}"; exit $EXIT_OK ;;
        --logs)       shift; do_logs "${1:-}"; exit $EXIT_OK ;;
        --watch)      shift; do_watch "${1:-3}"; exit $EXIT_OK ;;
        --stop)
            if [[ -f "$LOG_DIR/scrcpy-multi.pids" ]]; then
                while read -r pid _; do kill "$pid" 2>/dev/null || true; done < "$LOG_DIR/scrcpy-multi.pids"
                rm -f "$LOG_DIR/scrcpy-multi.pids"; ok "killed"
            else pkill -f 'scrcpy.*-s' && ok "killed" || warn "nothing to kill"; fi
            exit $EXIT_OK
            ;;
        "") : ;;
        *)  die "unknown flag: $1 (try --help)" $EXIT_ERR_DEP ;;
    esac

    need adb; ensure_scrcpy; adb start-server &>/dev/null || true
    log "scanning devices"
    local -a targets=()
    while IFS= read -r line; do [[ -n "$line" ]] && targets+=("$line"); done < <(collect_targets) || true
    [[ ${#targets[@]} -eq 0 ]] && die "no devices found" $EXIT_ERR_NO_DEVICE

    local -a filtered_targets=()
    local t
    for t in "${targets[@]}"; do
        local model; model=$(adb -s "$t" shell getprop ro.product.model 2>/dev/null | tr -d '\r' || true)
        if [[ -n "$only_pat" ]]; then if ! [[ "$t" =~ $only_pat || "$model" =~ $only_pat ]]; then continue; fi; fi
        if [[ -n "$exclude_pat" ]]; then if [[ "$t" =~ $exclude_pat || "$model" =~ $exclude_pat ]]; then continue; fi; fi
        filtered_targets+=("$t")
    done
    [[ ${#filtered_targets[@]} -eq 0 ]] && die "no devices matched filters" $EXIT_ERR_NO_DEVICE
    TARGETS=("${filtered_targets[@]}")

    if [[ "${PASTE_TEXT:-0}" -eq 1 ]]; then do_paste_text; exit $EXIT_OK; fi
    if [[ "${PASTE_CLIP:-0}" -eq 1 ]]; then do_paste_clip; exit $EXIT_OK; fi
    if [[ -n "${SCREENSHOT_DIR:-}" ]]; then do_screenshot "$SCREENSHOT_DIR"; exit $EXIT_OK; fi
    if [[ -n "${PUSH_FILE:-}" ]]; then do_push_file "$PUSH_FILE"; exit $EXIT_OK; fi
    if [[ -n "${PULL_FILE:-}" ]]; then do_pull_file "$PULL_FILE"; exit $EXIT_OK; fi
    if [[ -n "${APK_PATH:-}" ]]; then do_install_apk "$APK_PATH"; exit $EXIT_OK; fi

    ok "targets (${#TARGETS[@]}):"
    local idx=0
    for t in "${TARGETS[@]}"; do idx=$((idx+1)); printf '    %s[%d]%s %s\n' "$DIM" "$idx" "$R" "$t"; done
    launch_all "${TARGETS[@]}"
}
