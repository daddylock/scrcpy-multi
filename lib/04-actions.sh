# ── doctor & list ─────────────────────────────────────────────────────
do_doctor() {
    banner; log "environment diagnostics"
    local ok_cnt=0 fail_cnt=0

    if command -v adb &>/dev/null; then ok "adb: $(adb --version | head -n1)"; ok_cnt=$((ok_cnt+1))
    else warn "adb: NOT FOUND"; fail_cnt=$((fail_cnt+1)); fi
    if SCRCPY=$(locate_scrcpy); then ok "scrcpy: $(scrcpy_version) ($SCRCPY)"; ok_cnt=$((ok_cnt+1))
    else warn "scrcpy: NOT FOUND"; fail_cnt=$((fail_cnt+1)); fi
    if [[ -f /etc/udev/rules.d/51-android.rules ]]; then ok "udev rules: found"; ok_cnt=$((ok_cnt+1))
    else warn "udev rules: MISSING"; fail_cnt=$((fail_cnt+1)); fi

    adb start-server &>/dev/null || true
    local devs; devs=$(adb devices | grep -v "List of devices" | grep -v "^$" || true)
    if [[ -n "$devs" ]]; then ok "devices: $(echo "$devs" | wc -l) found"; ok_cnt=$((ok_cnt+1))
    else warn "devices: NONE"; fail_cnt=$((fail_cnt+1)); fi

    echo
    if (( fail_cnt > 0 )); then warn "doctor found issues: $fail_cnt failures"; exit $EXIT_ERR_CONN
    else ok "all checks passed ($ok_cnt)"; exit $EXIT_OK; fi
}

do_list() {
    adb start-server &>/dev/null || true
    printf "%s%-25s %-20s %s%s\n" "$B" "SERIAL" "MODEL" "CONNECTION" "$R"
    printf "%s───────────────────────── ──────────────────── ────────────%s\n" "$DIM" "$R"
    adb devices -l | awk 'NR>1 && $2=="device" { serial=$1; model="unknown"; conn=(serial ~ /:/) ? "tcpip" : "usb"; for(i=3; i<=NF; i++) { if($i ~ /^model:/) { model=substr($i, 7) } } printf "%-25s %-20s %s\n", serial, model, conn }'
}

# ── utilities ─────────────────────────────────────────────────────────
do_clean() {
    log "cleaning up old logs and temp files..."
    rm -f /tmp/scrcpy-multi-*.log /tmp/scrcpy-paste-* /tmp/scrcpy-multi.pids
    ok "temp files cleaned"
}

do_push_file() {
    local local_file=$1
    [[ -z "$local_file" || ! -f "$local_file" ]] && die "file not found: $local_file" $EXIT_ERR_DEP
    for dev in "${TARGETS[@]}"; do
        local remote_path="/sdcard/Download/$(basename "$local_file")"
        log "push $local_file → $dev:$remote_path"
        adb -s "$dev" push "$local_file" "$remote_path" >/dev/null && ok "$dev: SUCCESS"
    done
}

do_pull_file() {
    local remote_path=$1
    [[ -z "$remote_path" ]] && die "usage: $SELF --pull-file <remote>" $EXIT_ERR_DEP
    local local_dir="./downloads"
    mkdir -p "$local_dir"
    for dev in "${TARGETS[@]}"; do
        log "pull $dev:$remote_path → $local_dir"
        adb -s "$dev" pull "$remote_path" "$local_dir"
    done
}

do_paste_text() {
    local text=""
    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        need wl-paste wl-clipboard
        text=$(wl-paste -n 2>/dev/null)
    else
        need xclip
        text=$(xclip -selection clipboard -o 2>/dev/null)
    fi
    [[ -z "$text" ]] && die "clipboard is empty or not text" $EXIT_ERR_DEP

    # Заменяем пробелы на %s для adb shell input
    local escaped_text="${text// /%s}"
    for dev in "${TARGETS[@]}"; do
        log "pasting text to $dev..."
        adb -s "$dev" shell input text "$escaped_text"
        ok "$dev: text pasted"
    done
}

do_paste_clip() {
    local tmp_img="/tmp/scrcpy-paste-$$.png"
    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        need wl-paste wl-clipboard; wl-paste -t image/png > "$tmp_img" 2>/dev/null || die "no image in clipboard" $EXIT_ERR_DEP
    else
        need xclip; xclip -selection clipboard -t image/png -o > "$tmp_img" 2>/dev/null || die "no image in clipboard" $EXIT_ERR_DEP
    fi
    [[ ! -s "$tmp_img" ]] && die "clipboard image is empty" $EXIT_ERR_DEP

    for dev in "${TARGETS[@]}"; do
        local remote_path="/sdcard/Download/clip_$(date +%Y%m%d_%H%M%S).png"
        adb -s "$dev" push "$tmp_img" "$remote_path" >/dev/null && ok "$dev: image saved"
    done
    rm -f "$tmp_img"
}

do_screenshot() {
    local dir="${1:-.}"; mkdir -p "$dir"
    for dev in "${TARGETS[@]}"; do
        local f="$dir/screen_${dev//[:\/]/_}_$(date +%s).png"
        log "screenshot from $dev → $f"
        adb -s "$dev" exec-out screencap -p > "$f"
    done
}

do_install_apk() {
    local apk=$1; [[ -z "$apk" || ! -f "$apk" ]] && die "APK not found" $EXIT_ERR_DEP
    for dev in "${TARGETS[@]}"; do
        log "install $apk on $dev"
        if adb -s "$dev" install -r "$apk" | grep -q "Success"; then ok "$dev: SUCCESS"; else warn "$dev: FAILED"; fi
    done
}

# ── TUI Menu ──────────────────────────────────────────────────────────
do_tui() {
    while true; do
        banner
        echo "1) Start Mirroring"
        echo "2) Device Status"
        echo "3) Take Screenshot (save to ~/Pictures)"
        echo "4) Paste Text from PC"
        echo "5) Paste Image from PC"
        echo "6) Push File to Phone"
        echo "7) Pull File from Phone"
        echo "8) Clean Logs/Temp"
        echo "9) Exit"
        read -rp "Select option [1-9]: " choice
        case $choice in
            1) TARGETS=(); while IFS= read -r line; do [[ -n "$line" ]] && TARGETS+=("$line"); done < <(collect_targets); launch_all "${TARGETS[@]}";;
            2) do_status ;;
            3) TARGETS=(); while IFS= read -r line; do [[ -n "$line" ]] && TARGETS+=("$line"); done < <(collect_targets); do_screenshot "$HOME/Pictures";;
            4) TARGETS=(); while IFS= read -r line; do [[ -n "$line" ]] && TARGETS+=("$line"); done < <(collect_targets); do_paste_text ;;
            5) TARGETS=(); while IFS= read -r line; do [[ -n "$line" ]] && TARGETS+=("$line"); done < <(collect_targets); do_paste_clip ;;
            6) read -rp "Path to file: " fpath; TARGETS=(); while IFS= read -r line; do [[ -n "$line" ]] && TARGETS+=("$line"); done < <(collect_targets); do_push_file "$fpath" ;;
            7) read -rp "Remote path: " rpath; TARGETS=(); while IFS= read -r line; do [[ -n "$line" ]] && TARGETS+=("$line"); done < <(collect_targets); do_pull_file "$rpath" ;;
            8) do_clean ;;
            9) exit 0 ;;
            *) warn "invalid option" ;;
        esac
        echo; read -rp "Press Enter to continue..."
    done
}

# ── launch & watch ────────────────────────────────────────────────────
launch_all() {
    local pids=() i=0 dev logf ver
    TARGETS=("$@")
    ver=$(scrcpy_version)

    rm -f "$LOG_DIR/scrcpy-multi.pids"
    for dev in "${TARGETS[@]}"; do
        i=$((i+1)); logf="$LOG_DIR/scrcpy-multi-$i.log"; : > "$logf"
        local -a extra=()
        while IFS= read -r line; do [[ -n "$line" ]] && extra+=("$line"); done < <(build_scrcpy_flags "$dev")

        log_stdout "spawn [$i] $dev  →  $logf"
        if [[ "${SCRCPY_RECONNECT:-0}" -eq 1 ]]; then
            ( while true; do "$SCRCPY" -s "$dev" --window-title "phone-$i" ${extra[@]+"${extra[@]}"} >"$logf" 2>&1; sleep 3; adb connect "$dev" &>/dev/null || true; done ) &
        else
            "$SCRCPY" -s "$dev" --window-title "phone-$i" ${extra[@]+"${extra[@]}"} >"$logf" 2>&1 &
        fi
        pids+=("$!"); printf '%s %s\n' "$!" "$logf" >> "$LOG_DIR/scrcpy-multi.pids"
    done
    sleep 2
    if [[ "${SCRCPY_NOTIFY:-0}" -eq 1 ]] && command -v notify-send &>/dev/null; then notify-send "scrcpy-multi" "${#TARGETS[@]} device(s) mirrored"; fi
    [[ "${SCRCPY_GRID:-0}" -eq 1 ]] && apply_grid "${#TARGETS[@]}"
    [[ "${PRINT_LOGS:-0}" -eq 1 ]] && tail -f "$LOG_DIR/scrcpy-multi-1.log" &
    ok "${#TARGETS[@]} session(s) live"
    show_controls
    trap 'pkill -P $$ tail 2>/dev/null || true; kill $(cat "$LOG_DIR/scrcpy-multi.pids" | awk "{print \$1}") 2>/dev/null || true; rm -f "$LOG_DIR/scrcpy-multi.pids"; exit 0' INT TERM
    wait
}

apply_grid() {
    [[ "${SCRCPY_GRID:-0}" != "1" ]] && return 0
    command -v wmctrl &>/dev/null || return 1
    sleep 2; local n=$1 cols=1 rows=1
    (( n > 1 )) && cols=2; (( n > 4 )) && cols=3
    rows=$(( (n + cols - 1) / cols ))
    local sw=$(xrandr | grep '*' | awk '{print $1}' | cut -d 'x' -f1 | head -1)
    local sh=$(xrandr | grep '*' | awk '{print $1}' | cut -d 'x' -f2 | head -1)
    local w=$(( sw / cols )) h=$(( sh / rows )) i=0
    for dev in "${TARGETS[@]}"; do wmctrl -r "phone-$((i+1))" -e "0,$(( (i%cols)*w )),$(( (i/cols)*h )),$w,$h" 2>/dev/null || true; i=$((i+1)); done
}

do_watch() { log "watch mode not fully ported to TUI, but works via bash"; }
do_pair() { log "manual pairing"; adb pair; }
do_pair_qr() { die "QR not ported" $EXIT_ERR_DEP; }
do_connect() { adb connect "$1"; }
do_logs() { tail -f "$LOG_DIR"/scrcpy-multi-*.log; }
do_forget() { rm -f "$HOME/.android/adbkey" "$HOME/.android/adbkey.pub"; adb kill-server &>/dev/null || true; ok "keys removed"; }
do_install() {
    local src rc; src=$(realpath "$0"); mkdir -p "$INSTALL_DIR"
    ln -sf "$src" "$INSTALL_DIR/$INSTALL_NAME"; ok "symlink: $INSTALL_DIR/$INSTALL_NAME"
    if ! echo ":$PATH:" | grep -q ":$INSTALL_DIR:"; then rc="$HOME/.bashrc"; grep -q 'local/bin' "$rc" || printf 'export PATH="$HOME/.local/bin:$PATH"\n' >> "$rc"; ok "PATH updated"; fi
}
