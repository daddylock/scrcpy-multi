# ── version-aware flags ───────────────────────────────────────────────
scrcpy_version() {
    "$SCRCPY" --version 2>/dev/null \
        | awk 'NR==1 {for(i=1;i<=NF;i++) if($i ~ /^[0-9]+\.[0-9]+/) {print $i; exit}}'
}
version_ge() { printf '%s\n%s\n' "$2" "$1" | sort -V -C; }

build_scrcpy_flags() {
    local serial="${1:-}"
    local -a f=()
    local ver; ver=$(scrcpy_version); [[ -z "$ver" ]] && ver="0.0.0"

    version_ge "$ver" "2.0" && f+=(--no-audio)
    f+=(--max-size="${SCRCPY_MAX_SIZE:-1280}")
    
    if version_ge "$ver" "2.0"; then
        f+=(--video-bit-rate="${SCRCPY_BITRATE:-4M}")
    else
        f+=(--bit-rate="${SCRCPY_BITRATE:-4M}")
    fi
    
    [[ -n "${SCRCPY_SHORTCUT_MOD:-}" ]] && f+=(--shortcut-mod="${SCRCPY_SHORTCUT_MOD}")
    [[ -n "${SCRCPY_MAX_FPS:-}" ]] && f+=(--max-fps="${SCRCPY_MAX_FPS}")
    f+=(--keyboard="${SCRCPY_KEYBOARD:-uhid}")
    [[ -n "${SCRCPY_HWDEC:-}" ]] && f+=(--hwdec="${SCRCPY_HWDEC}")
    
    if [[ -n "${SCRCPY_CODEC:-}" ]]; then
        version_ge "$ver" "2.0" && f+=(--video-codec="${SCRCPY_CODEC}") || warn "scrcpy $ver < 2.0 — --video-codec not supported" >&2
    fi
    [[ "${PRINT_FPS:-0}" -eq 1 ]] && f+=(--print-fps)

    # RECORDING
    if [[ -n "${RECORD_PATH:-}" ]]; then
        local out="${RECORD_PATH//%d/$serial}"
        f+=(--record="$out")
    fi

    local enable_audio="${SCRCPY_AUDIO:-0}"
    local audio_src="${SCRCPY_AUDIO_SOURCE:-output}"
    if [[ "$enable_audio" -eq 1 ]]; then
        if version_ge "$ver" "2.0"; then
            local -a tmp=()
            local item
            for item in "${f[@]}"; do [[ "$item" == "--no-audio" ]] && continue; tmp+=("$item"); done
            f=("${tmp[@]}")
            f+=(--audio-source="$audio_src")
        else
            warn "scrcpy $ver < 2.0 — audio not supported, ignoring --audio" >&2
        fi
    fi

    if [[ -n "$serial" && -n "${PER_DEVICE_ARGS[$serial]:-}" ]]; then
        local -a dev_args
        read -ra dev_args <<< "${PER_DEVICE_ARGS[$serial]}"
        f+=("${dev_args[@]}")
    fi

    if [[ -n "${SCRCPY_EXTRA_ARGS:-}" ]]; then
        local -a user_args
        read -ra user_args <<< "${SCRCPY_EXTRA_ARGS}"
        f+=("${user_args[@]}")
    fi

    printf '%s\n' "${f[@]}"
}
