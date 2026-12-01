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

# ── status & monitor ──────────────────────────────────────────────────
do_status() {
    local -a targets=()
    while IFS= read -r line; do [[ -n "$line" ]] && targets+=("$line"); done < <(collect_targets 2>/dev/null) || true
    
    if [[ ${#targets[@]} -eq 0 ]]; then
        printf "\n%s[!] no devices found%s\n" "$YEL" "$R"
        return 0
    fi

    printf "%s%-22s %-18s %-10s %-10s %-8s%s\n" "$B" "SERIAL" "MODEL" "BATTERY" "TEMP" "PING" "$R"
    printf "%s────────────────────── ────────────────── ────────── ────────── ────────%s\n" "$DIM" "$R"

    local dev
    for dev in "${targets[@]}"; do
        local model bat temp ping_time ip
        model=$(adb -s "$dev" shell getprop ro.product.model 2>/dev/null | tr -d '\r' || echo "unknown")
        
        bat=$(adb -s "$dev" shell dumpsys battery 2>/dev/null | awk '/level/ {print $2}' | tr -d '\r')
        [[ -z "$bat" ]] && bat="??"
        
        temp=$(adb -s "$dev" shell dumpsys battery 2>/dev/null | awk '/temperature/ {print $2/10}' | tr -d '\r')
        [[ -z "$temp" ]] && temp="??"
        [[ "$temp" != "??" ]] && temp="${temp}°C"
        
        if [[ "$dev" == *":"* ]]; then
            ip="${dev%:*}"
            ping_time=$(ping -c 1 -W 1 "$ip" 2>/dev/null | grep -oP 'time=\K[0-9.]+' || echo "offline")
            [[ -n "$ping_time" && "$ping_time" != "offline" ]] && ping_time="${ping_time}ms"
        else
            ping_time="usb"
        fi
        
        printf "%-22s %-18s %-10s %-10s %-8s\n" "$dev" "${model:0:17}" "$bat%" "$temp" "$ping_time"
    done
    echo
}

do_monitor() {
    trap 'printf "\n%sMonitor stopped.%s\n" "$DIM" "$R"; return 0' INT TERM
    while true; do
        clear
        banner
        log "live monitor (ctrl-c to exit)"
        do_status
        sleep 2
    done
}

# ── utilities ─────────────────────────────────────────────────────────
do_clean() {
    log "cleaning up old logs and temp files..."
    rm -f /tmp/scrcpy-multi-*.log /tmp/scrcpy-paste-* /tmp/scrcpy-multi.pids /tmp/scrcpy-multi-stats.tmp
    ok "temp files cleaned"
}

do_push_file() {
    local local_file=$1
    [[ -z "$local_file" || ! -f "$local_file" ]] && { warn "file not found: $local_file"; return 1; }
    for dev in "${TARGETS[@]}"; do
        local remote_path="/sdcard/Download/$(basename "$local_file")"
        log "push $local_file → $dev:$remote_path"
        adb -s "$dev" push "$local_file" "$remote_path" >/dev/null && ok "$dev: SUCCESS"
    done
}

do_pull_file() {
    local remote_path=$1
    [[ -z "$remote_path" ]] && { warn "remote path is empty"; return 1; }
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
        need wl-paste wl-clipboard; text=$(wl-paste -n 2>/dev/null)
    else
        need xclip; text=$(xclip -selection clipboard -o 2>/dev/null)
    fi
    [[ -z "$text" ]] && { warn "clipboard is empty or not text"; return 1; }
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
        need wl-paste wl-clipboard; wl-paste -t image/png > "$tmp_img" 2>/dev/null || { warn "no image in clipboard"; return 1; }
    else
        need xclip; xclip -selection clipboard -t image/png -o > "$tmp_img" 2>/dev/null || { warn "no image in clipboard"; return 1; }
    fi
    [[ ! -s "$tmp_img" ]] && { warn "clipboard image is empty"; return 1; }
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
    local apk=$1; [[ -z "$apk" || ! -f "$apk" ]] && { warn "APK not found"; return 1; }
    for dev in "${TARGETS[@]}"; do
        log "install $apk on $dev"
        if adb -s "$dev" install -r "$apk" | grep -q "Success"; then ok "$dev: SUCCESS"; else warn "$dev: FAILED"; fi
    done
}

# ── TUI Menu ──────────────────────────────────────────────────────────
do_tui() {
    local choice=""
    local MONITOR_PID=""
    local stats_file="/tmp/scrcpy-multi-stats.tmp"
    local trap_cmd='kill "$MONITOR_PID" 2>/dev/null || true; rm -f "$stats_file"; clear; exit 0'

    ( while true; do do_status > "$stats_file" 2>/dev/null; sleep 2; done ) &
    MONITOR_PID=$!
    trap "$trap_cmd" INT TERM

    while true; do
        clear
        banner
        if [[ -f "$stats_file" ]]; then cat "$stats_file"; else echo -e "${DIM}Loading stats...${R}\n"; fi

        printf "%s────────────────────────────────────────────────────────%s\n" "$DIM" "$R"
        printf '  %s1)%s Start Mirroring\n' "$CYN" "$R"
        printf '  %s2)%s Take Screenshot (save to ~/Pictures)\n' "$CYN" "$R"
        printf '  %s3)%s Paste Text from PC\n' "$CYN" "$R"
        printf '  %s4)%s Paste Image from PC\n' "$CYN" "$R"
        printf '  %s5)%s Push File to Phone\n' "$CYN" "$R"
        printf '  %s6)%s Pull File from Phone\n' "$CYN" "$R"
        printf '  %s7)%s Clean Logs/Temp\n' "$CYN" "$R"
        printf '  %s8)%s Exit\n' "$CYN" "$R"
        printf '\n'
        
        read -t 1 -n 1 -rp "Select option [1-8]: " choice || true
        if [[ -z "$choice" ]]; then continue; fi
        echo

        if [[ "$choice" =~ ^[1-6]$ ]]; then
            TARGETS=()
            while IFS= read -r line; do [[ -n "$line" ]] && TARGETS+=("$line"); done < <(collect_targets)
            if [[ ${#TARGETS[@]} -eq 0 ]]; then
                warn "No devices connected."
                read -rp "Press Enter to return..." || true
                continue
            fi
        fi

        case $choice in
            1) launch_all "${TARGETS[@]}" ;;
            2) do_screenshot "$HOME/Pictures"; read -rp "Press Enter..." || true;;
            3) do_paste_text; read -rp "Press Enter..." || true;;
            4) do_paste_clip; read -rp "Press Enter..." || true;;
            5) read -rp "Path to local file: " fpath || true; if [[ -n "$fpath" ]]; then do_push_file "$fpath"; fi; read -rp "Press Enter..." || true;;
            6) read -rp "Remote path (e.g., /sdcard/DCIM): " rpath || true; if [[ -n "$rpath" ]]; then do_pull_file "$rpath"; fi; read -rp "Press Enter..." || true;;
            7) do_clean; read -rp "Press Enter..." || true;;
            8) kill "$MONITOR_PID" 2>/dev/null || true; rm -f "$stats_file"; exit 0 ;;
            *) ;;
        esac
    done
}

# ── launch & watch ────────────────────────────────────────────────────
launch_all() {
    local pids=() i=0 dev logf ver
    TARGETS=("$@")
    ver=$(scrcpy_version)

    local old_trap; old_trap=$(trap -p INT)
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
    
    ok "${#TARGETS[@]} session(s) live. Press Ctrl+C to stop."
    show_controls
    
    trap 'pkill -P $$ tail 2>/dev/null || true; if [[ -f "$LOG_DIR/scrcpy-multi.pids" ]]; then kill $(cat "$LOG_DIR/scrcpy-multi.pids" | awk "{print \$1}") 2>/dev/null || true; rm -f "$LOG_DIR/scrcpy-multi.pids"; fi; return 0' INT TERM
    wait
    
    if [[ -n "$old_trap" ]]; then eval "$old_trap"; else trap - INT TERM; fi
}

# ВОЗВРАЩЕННЫЙ WATCH MODE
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
