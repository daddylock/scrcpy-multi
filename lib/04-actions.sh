# ── doctor & list ─────────────────────────────────────────────────────
do_doctor() {
    banner
    log "environment diagnostics"
    local ok_cnt=0 fail_cnt=0

    if command -v adb &>/dev/null; then ok "adb: $(adb --version | head -n1)"; ok_cnt=$((ok_cnt+1))
    else warn "adb: NOT FOUND"; fail_cnt=$((fail_cnt+1)); fi

    if SCRCPY=$(locate_scrcpy); then ok "scrcpy: $(scrcpy_version) ($SCRCPY)"; ok_cnt=$((ok_cnt+1))
    else warn "scrcpy: NOT FOUND"; fail_cnt=$((fail_cnt+1)); fi

    if [[ -f /etc/udev/rules.d/51-android.rules ]]; then ok "udev rules: found"; ok_cnt=$((ok_cnt+1))
    else warn "udev rules: MISSING (run: sudo apt install android-sdk-platform-tools-common)"; fail_cnt=$((fail_cnt+1)); fi

    adb start-server &>/dev/null || true
    local devs; devs=$(adb devices | grep -v "List of devices" | grep -v "^$" || true)
    if [[ -n "$devs" ]]; then ok "devices: $(echo "$devs" | wc -l) found"; ok_cnt=$((ok_cnt+1))
    else warn "devices: NONE (plug USB or check Wi-Fi)"; fail_cnt=$((fail_cnt+1)); fi

    echo
    if (( fail_cnt > 0 )); then warn "doctor found issues: $fail_cnt failures"; exit $EXIT_ERR_CONN
    else ok "all checks passed ($ok_cnt)"; exit $EXIT_OK; fi
}

do_list() {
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

# ── file transfer & apk ───────────────────────────────────────────────
do_screenshot() {
    local dir="${1:-.}"
    mkdir -p "$dir"
    local count=0
    for dev in "${@:2}"; do
        count=$((count+1))
        local f="$dir/screen_${dev//[:\/]/_}_$(date +%s).png"
        log "screenshot from $dev → $f"
        adb -s "$dev" exec-out screencap -p > "$f"
    done
    [[ $count -eq 0 ]] && warn "no devices to screenshot" || ok "$count screenshot(s) saved to $dir"
}

do_push() {
    local local_file=$1; local remote_path=$2
    [[ -z "$local_file" || -z "$remote_path" ]] && die "usage: $SELF --push <local> <remote>" $EXIT_ERR_DEP
    [[ ! -f "$local_file" ]] && die "file not found: $local_file" $EXIT_ERR_DEP
    for dev in "${TARGETS[@]}"; do
        log "push $local_file → $dev:$remote_path"
        adb -s "$dev" push "$local_file" "$remote_path"
    done
}

do_pull() {
    local remote_path=$1; local local_dir=$2
    [[ -z "$remote_path" || -z "$local_dir" ]] && die "usage: $SELF --pull <remote> <local_dir>" $EXIT_ERR_DEP
    mkdir -p "$local_dir"
    for dev in "${TARGETS[@]}"; do
        log "pull $dev:$remote_path → $local_dir"
        adb -s "$dev" pull "$remote_path" "$local_dir"
    done
}

do_install_apk() {
    local apk=$1
    [[ -z "$apk" || ! -f "$apk" ]] && die "usage: $SELF --install-apk <path>" $EXIT_ERR_DEP
    for dev in "${TARGETS[@]}"; do
        log "install $apk on $dev"
        if adb -s "$dev" install -r "$apk" | grep -q "Success"; then ok "$dev: SUCCESS"
        else warn "$dev: FAILED"; fi
    done
}

do_paste_clip() {
    if [[ ${#TARGETS[@]} -eq 0 ]]; then
        die "no devices connected" $EXIT_ERR_NO_DEVICE
    fi

    local tmp_img="/tmp/scrcpy-paste-$$.png"
    log "reading image from clipboard..."

    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        need wl-paste wl-clipboard
        if ! wl-paste -t image/png > "$tmp_img" 2>/dev/null; then
            rm -f "$tmp_img"
            die "clipboard does not contain an image (or wl-paste failed)" $EXIT_ERR_DEP
        fi
    else
        need xclip
        if ! xclip -selection clipboard -t image/png -o > "$tmp_img" 2>/dev/null; then
            rm -f "$tmp_img"
            die "clipboard does not contain an image (or xclip failed)" $EXIT_ERR_DEP
        fi
    fi

    if [[ ! -s "$tmp_img" ]]; then
        rm -f "$tmp_img"
        die "clipboard image is empty" $EXIT_ERR_DEP
    fi

    for dev in "${TARGETS[@]}"; do
        local remote_path="/sdcard/Download/clip_$(date +%Y%m%d_%H%M%S).png"
        log "pushing image to $dev:$remote_path"
        if adb -s "$dev" push "$tmp_img" "$remote_path" >/dev/null 2>&1; then
            ok "$dev: image saved to $remote_path"
        else
            warn "$dev: failed to push image"
        fi
    done
    rm -f "$tmp_img"
    ok "done. check /sdcard/Download/ on your devices"
}

# ── window grid ───────────────────────────────────────────────────────
apply_grid() {
    [[ "${SCRCPY_GRID:-0}" != "1" ]] && return 0
    
    if ! command -v wmctrl &>/dev/null; then warn "wmctrl missing, skipping grid layout"; return 1; fi
    
    log "applying window grid layout..."
    sleep 2
    
    local n=$1
    local cols=1 rows=1
    (( n > 1 )) && cols=2
    (( n > 4 )) && cols=3
    rows=$(( (n + cols - 1) / cols ))
    
    local sw=$(xrandr | grep '*' | awk '{print $1}' | cut -d 'x' -f1 | head -1)
    local sh=$(xrandr | grep '*' | awk '{print $1}' | cut -d 'x' -f2 | head -1)
    local w=$(( sw / cols ))
    local h=$(( sh / rows ))
    
    local i=0
    for dev in "${TARGETS[@]}"; do
        local title="phone-$((i+1))"
        local c=$(( i % cols ))
        local r=$(( i / cols ))
        local x=$(( c * w ))
        local y=$(( r * h ))
        wmctrl -r "$title" -e "0,$x,$y,$w,$h" 2>/dev/null || true
        i=$((i+1))
    done
}

# ── launch ────────────────────────────────────────────────────────────
launch_all() {
    local pids=() i=0 dev logf ver
    TARGETS=("$@")
    ver=$(scrcpy_version)
    version_ge "${ver:-0}" "2.0" || warn "scrcpy $ver < 2.0 — camera mode unavailable"

    rm -f "$LOG_DIR/scrcpy-multi.pids"
    for dev in "${TARGETS[@]}"; do
        i=$((i+1)); logf="$LOG_DIR/scrcpy-multi-$i.log"; : > "$logf"
        local -a extra=()
        while IFS= read -r line; do [[ -n "$line" ]] && extra+=("$line"); done < <(build_scrcpy_flags "$dev")

        log_stdout "spawn [$i] $dev  →  $logf"
        
        if [[ "${SCRCPY_RECONNECT:-0}" -eq 1 ]]; then
            (
                while true; do
                    "$SCRCPY" -s "$dev" --window-title "phone-$i" ${extra[@]+"${extra[@]}"} >"$logf" 2>&1
                    warn "session $i died. Reconnecting in 3s..."
                    sleep 3
                    adb connect "$dev" &>/dev/null || true
                done
            ) &
            pids+=("$!")
        else
            "$SCRCPY" -s "$dev" --window-title "phone-$i" ${extra[@]+"${extra[@]}"} >"$logf" 2>&1 &
            pids+=("$!")
        fi
        printf '%s %s\n' "$!" "$logf" >> "$LOG_DIR/scrcpy-multi.pids"
    done

    sleep 2
    if [[ "${SCRCPY_NOTIFY:-0}" -eq 1 ]] && command -v notify-send &>/dev/null; then
        notify-send "scrcpy-multi" "${#TARGETS[@]} device(s) connected and mirrored"
    fi

    apply_grid "${#TARGETS[@]}"

    if [[ "${PRINT_LOGS:-0}" -eq 1 ]]; then
        log "Tailing log for session 1 (ctrl-c stops all)"
        tail -f "$LOG_DIR/scrcpy-multi-1.log" &
    fi

    ok "${#TARGETS[@]} session(s) live"
    show_controls
    
    trap 'pkill -P $$ tail 2>/dev/null || true; kill $(cat "$LOG_DIR/scrcpy-multi.pids" | awk "{print \$1}") 2>/dev/null || true; rm -f "$LOG_DIR/scrcpy-multi.pids"; exit 0' INT TERM
    wait
}

# ── watch & etc ───────────────────────────────────────────────────────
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

do_pair() {
    log "wireless pairing (Android 11+)"
    echo; warn "on the phone: Settings → System → Developer options → Wireless debugging → Pair device"
    local endpoints; endpoints=$(adb mdns services 2>/dev/null | awk '/_adb-tls-pairing/ {print $NF}' || true)
    if [[ -n "$endpoints" ]]; then ok "mDNS endpoints:"; printf '%s\n' "$endpoints" | sed 's/^/    /'
    else warn "mDNS found nothing — enter IP:PORT manually"; fi
    if adb pair; then ok "paired"; warn "run: $SELF --connect <IP:PORT>"
    else die "pairing failed" $EXIT_ERR_CONN; fi
}

do_pair_qr() {
    command -v adb-wifi-qr &>/dev/null || die "adb-wifi-qr not found (pip install adb-wifi-qr)" $EXIT_ERR_DEP
    if adb-wifi-qr --connect; then ok "paired via QR"; else die "QR failed" $EXIT_ERR_CONN; fi
}

do_connect() {
    adb connect "$1" || die "connect failed" $EXIT_ERR_CONN; ok "connected"
}

do_logs() {
    local n=${1:-}
    if [[ -n "$n" ]]; then tail -f "$LOG_DIR/scrcpy-multi-$n.log"; else tail -f "$LOG_DIR"/scrcpy-multi-*.log; fi
}

do_forget() {
    rm -f "$HOME/.android/adbkey" "$HOME/.android/adbkey.pub"; adb kill-server &>/dev/null || true; ok "keys removed"
}

do_install() {
    local src rc; src=$(realpath "$0"); mkdir -p "$INSTALL_DIR"
    ln -sf "$src" "$INSTALL_DIR/$INSTALL_NAME"; ok "symlink: $INSTALL_DIR/$INSTALL_NAME"
    if ! echo ":$PATH:" | grep -q ":$INSTALL_DIR:"; then
        rc="$HOME/.bashrc"; grep -q 'local/bin' "$rc" || printf 'export PATH="$HOME/.local/bin:$PATH"\n' >> "$rc"; ok "PATH updated"
    fi
}
