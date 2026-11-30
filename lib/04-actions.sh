# ── doctor & list ─────────────────────────────────────────────────────
do_doctor() {
    banner
    log "environment diagnostics"
    local ok_cnt=0 fail_cnt=0

    if command -v adb &>/dev/null; then
        ok "adb: $(adb --version | head -n1)"
        ok_cnt=$((ok_cnt+1))
    else
        warn "adb: NOT FOUND"; fail_cnt=$((fail_cnt+1))
    fi

    if SCRCPY=$(locate_scrcpy); then
        ok "scrcpy: $(scrcpy_version) ($SCRCPY)"
        ok_cnt=$((ok_cnt+1))
    else
        warn "scrcpy: NOT FOUND"; fail_cnt=$((fail_cnt+1))
    fi

    if [[ -f /etc/udev/rules.d/51-android.rules ]] || [[ -f /etc/udev/rules.d/51-android.rules.d/51-android.rules ]]; then
        ok "udev rules: found"; ok_cnt=$((ok_cnt+1))
    else
        warn "udev rules: MISSING (run: sudo apt install android-sdk-platform-tools-common)"
        fail_cnt=$((fail_cnt+1))
    fi

    adb start-server &>/dev/null || true
    local devs
    devs=$(adb devices | grep -v "List of devices" | grep -v "^$" || true)
    if [[ -n "$devs" ]]; then
        ok "devices: $(echo "$devs" | wc -l) found"; ok_cnt=$((ok_cnt+1))
    else
        warn "devices: NONE (plug USB or check Wi-Fi)"; fail_cnt=$((fail_cnt+1))
    fi

    echo
    if (( fail_cnt > 0 )); then
        warn "doctor found issues: $fail_cnt failures"
        exit $EXIT_ERR_CONN
    else
        ok "all checks passed ($ok_cnt)"
        exit $EXIT_OK
    fi
}

do_list() {
    if ! command -v adb &>/dev/null; then die "adb is not installed" $EXIT_ERR_DEP; fi
    adb start-server &>/dev/null || true
    printf "%s%-25s %-20s %s%s\n" "$B" "SERIAL" "MODEL" "CONNECTION" "$R"
    printf "%s───────────────────────── ──────────────────── ────────────%s\n" "$DIM" "$R"
    adb devices -l | awk 'NR>1 && $2=="device" {
        serial=$1; model="unknown";
        conn=(serial ~ /:/) ? "tcpip" : "usb";
        for(i=3; i<=NF; i++) { if($i ~ /^model:/) { model=substr($i, 7) } }
        printf "%-25s %-20s %s\n", serial, model, conn
    }'
}

# ── launch & watch ────────────────────────────────────────────────────
launch_all() {
    local pids=() i=0 dev logf ver
    ver=$(scrcpy_version)
    version_ge "${ver:-0}" "2.0" || warn "scrcpy $ver < 2.0 — camera mode unavailable"

    rm -f "$LOG_DIR/scrcpy-multi.pids"
    for dev in "$@"; do
        i=$((i+1)); logf="$LOG_DIR/scrcpy-multi-$i.log"; : > "$logf"
        local -a extra=()
        while IFS= read -r line; do [[ -n "$line" ]] && extra+=("$line"); done < <(build_scrcpy_flags "$dev")

        log_stdout "spawn [$i] $dev  →  $logf"
        "$SCRCPY" -s "$dev" --window-title "phone-$i" ${extra[@]+"${extra[@]}"} >"$logf" 2>&1 &
        pids+=("$!")
        printf '%s %s\n' "$!" "$logf" >> "$LOG_DIR/scrcpy-multi.pids"
    done
    sleep 2
    local alive=0 k
    for k in "${!pids[@]}"; do
        if kill -0 "${pids[$k]}" 2>/dev/null; then alive=$((alive+1))
        else warn "session $((k+1)) DIED — log tail:"; sed 's/^/    /' "$LOG_DIR/scrcpy-multi-$((k+1)).log" | tail -15 || true; fi
    done
    (( alive == 0 )) && die "all sessions died — see logs above" $EXIT_ERR_CONN
    ok "$alive session(s) live"
    show_controls
    trap 'kill "${pids[@]}" 2>/dev/null || true; wait 2>/dev/null || true; exit 0' INT TERM
    wait
}

do_watch() {
    local interval=${1:-3}
    need adb; ensure_scrcpy
    declare -A active=(); local counter=0 w
    trap 'printf "\n"; ok "watch stopped"; exit 0' INT TERM
    log "watch mode — ${interval}s interval, ctrl-c to stop"; show_controls

    while true; do
        local -a current=() uniq=()
        local s
        for s in $(list_usb); do w=$(promote_usb "$s" 2>/dev/null) && current+=("$w"); done
        while IFS= read -r w; do [[ -n "$w" ]] && current+=("$w"); done < <(list_wifi)

        declare -A seen=()
        for w in "${current[@]}"; do [[ -n "${seen[$w]:-}" ]] && continue; seen[$w]=1; uniq+=("$w"); done

        for w in "${uniq[@]}"; do
            if [[ -z "${active[$w]:-}" ]]; then
                counter=$((counter+1)); ok "new device: $w  →  session $counter"
                local logf="$LOG_DIR/scrcpy-multi-w$counter.log"; : > "$logf"
                local -a extra=()
                while IFS= read -r line; do [[ -n "$line" ]] && extra+=("$line"); done < <(build_scrcpy_flags "$w")
                "$SCRCPY" -s "$w" --window-title "phone-$counter" ${extra[@]+"${extra[@]}"} >"$logf" 2>&1 &
                active[$w]=$!
            fi
        done

        for w in "${!active[@]}"; do
            local found=0 t
            for t in "${uniq[@]}"; do [[ "$t" == "$w" ]] && { found=1; break; }; done
            if (( found == 0 )); then warn "gone: $w"; unset "active[$w]"; fi
        done
        sleep "$interval"
    done
}

# ── pair / connect / logs / install / forget ──────────────────────────
do_pair() {
    log "wireless pairing (Android 11+)"
    echo; warn "on the phone first:"
    printf '    Settings → System → Developer options → Wireless debugging\n    → Pair device with pairing code\n\n'
    local endpoints; endpoints=$(adb mdns services 2>/dev/null | awk '/_adb-tls-pairing/ {print $NF}' || true)
    if [[ -n "$endpoints" ]]; then ok "mDNS discovered pairing endpoints:"; printf '%s\n' "$endpoints" | sed 's/^/    /'
    else warn "mDNS ничего не нашёл — введи вручную"; fi
    echo; log "запускаю adb pair (интерактивно)"
    if adb pair; then
        ok "paired"; echo; warn "теперь возьми IP:PORT из раздела 'IP address & Port' на телефоне"
        warn "и выполни:  $SELF --connect <IP:PORT>"
    else die "pairing failed" $EXIT_ERR_CONN; fi
}

do_pair_qr() {
    if ! command -v adb-wifi-qr &>/dev/null; then warn "adb-wifi-qr не найден — установи: pip install adb-wifi-qr"; exit $EXIT_ERR_DEP; fi
    log "QR-спаривание (Android 11+)"
    if adb-wifi-qr --connect; then ok "спарено и подключено по QR"
    else warn "QR-спаривание не удалось"; exit $EXIT_ERR_CONN; fi
}

do_connect() {
    local addr=$1
    [[ -z "$addr" ]] && die "usage: $SELF --connect <IP>:<PORT>" $EXIT_ERR_DEP
    log "connecting to $addr"; adb connect "$addr" || die "connect failed" $EXIT_ERR_CONN
    ok "connected — run: $SELF"
}

do_logs() {
    local n=${1:-}
    if [[ -n "$n" ]]; then
        local f="$LOG_DIR/scrcpy-multi-$n.log"; [[ -f "$f" ]] || die "no log for session $n" $EXIT_ERR_DEP; tail -f "$f"
    else
        shopt -s nullglob; local files=("$LOG_DIR"/scrcpy-multi-*.log); shopt -u nullglob
        (( ${#files[@]} == 0 )) && die "no logs yet" $EXIT_ERR_DEP; tail -f "${files[@]}"
    fi
}

do_forget() {
    log "clearing local adb keys and stopping server"
    rm -f "$HOME/.android/adbkey" "$HOME/.android/adbkey.pub"
    adb kill-server &>/dev/null || true
    ok "local ADB keys removed. Server stopped."
    warn "to also revoke trust on the phone:"
    printf '    Settings → System → Developer options → Revoke USB debugging authorizations\n'
}

do_install() {
    local src rc; src=$(realpath "$0"); mkdir -p "$INSTALL_DIR"
    ln -sf "$src" "$INSTALL_DIR/$INSTALL_NAME"; ok "symlink: $INSTALL_DIR/$INSTALL_NAME → $src"
    if ! echo ":$PATH:" | grep -q ":$INSTALL_DIR:"; then
        warn "$INSTALL_DIR не в PATH"; rc="$HOME/.bashrc"
        if ! grep -q 'local/bin' "$rc" 2>/dev/null; then
            printf 'export PATH="$HOME/.local/bin:$PATH"\n' >> "$rc"; ok "добавил в $rc — выполни: source $rc"
        fi
    else ok "PATH уже содержит $INSTALL_DIR"; fi
    ok "готово — запускай из любого места: $INSTALL_NAME"
}
