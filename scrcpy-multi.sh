#!/usr/bin/env bash
#
# scrcpy-multi — wireless android mirror driver
# https://github.com/daddylock/scrcpy-multi
#
set -euo pipefail

readonly SELF="$(basename "$0")"
readonly VERSION="2.4.0"
readonly INSTALL_DIR="$HOME/.local/bin"
readonly INSTALL_NAME="scrcpy-multi"
readonly LOG_DIR="${TMPDIR:-/tmp}"

# exit codes
readonly EXIT_OK=0
readonly EXIT_ERR_NO_DEVICE=1
readonly EXIT_ERR_DEP=2
readonly EXIT_ERR_CONN=3

# ── ui ────────────────────────────────────────────────────────────────
R=$'\033[0m'; B=$'\033[1m'; DIM=$'\033[2m'
RED=$'\033[31m'; GRN=$'\033[32m'; YEL=$'\033[33m'; CYN=$'\033[36m'; MAG=$'\033[35m'

log()        { printf '%s[*]%s %s\n' "$CYN" "$R" "$*" >&2; }
log_stdout() { printf '%s[*]%s %s\n' "$CYN" "$R" "$*"; }
ok()         { printf '%s[+]%s %s\n' "$GRN" "$R" "$*"; }
warn()       { printf '%s[!]%s %s\n' "$YEL" "$R" "$*" >&2; }
die()        { printf '%s[x]%s %s\n' "$RED" "$R" "$*" >&2; exit "${2:-$EXIT_ERR_NO_DEVICE}"; }

banner() {
    printf '%s' "$MAG"
    cat <<'EOF'
    ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
    █  scrcpy-multi  ·  wireless android  █
    █  mirror driver                v2.4.0 █
    ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
EOF
    printf '%s\n\n' "$R"
}

show_controls() {
    printf '\n%s─── controls ───%s\n' "$DIM" "$R"
    printf '  another terminal:\n'
    printf '    %sscrcpy-multi --stop%s         kill all sessions\n'            "$CYN" "$R"
    printf '    %sscrcpy-multi --logs [N]%s     tail logs (N = session number)\n' "$CYN" "$R"
    printf '    %sscrcpy-multi --list%s         list detected devices\n'         "$CYN" "$R"
    printf '    %sscrcpy-multi --watch%s        auto-launch on plug-in\n'        "$CYN" "$R"
    printf '    %sscrcpy-multi --doctor%s       check environment health\n'      "$CYN" "$R"
    printf '\n  inside scrcpy window:\n'
    printf '    MOD is Alt (or Super). Change with: SCRCPY_SHORTCUT_MOD=lctrl\n'
    printf '    Alt+H  Home        Alt+B  Back        Alt+S  Recent\n'
    printf '    Alt+P  Screen off  Alt+O  Black+keep  Alt+R  Rotate\n'
    printf '    Alt+F  Fullscreen  Alt+Q  Close       Ctrl+Shift+V Paste\n'
    printf '%s─────────────────%s\n\n' "$DIM" "$R"
}

usage() {
    cat <<EOF
${B}usage${R}: $SELF [flags]

  (none)                scan devices, promote USB → Wi-Fi, launch
  --audio               enable audio forwarding (default: off)
  --no-audio            disable audio forwarding (default)
  --audio-source <src>  output (default) | mic | playback
  --fps                 print actual FPS to the session log
  --pair                pair new device via wireless debugging (Android 11+)
  --pair-qr             pair via QR code (Android 11+, needs adb-wifi-qr)
  --connect <IP:PORT>   connect to wireless-debugging address
  --watch [N]           watch mode: auto-launch when new device appears (N sec)
  --logs [N]            tail logs (all, or specific session N)
  --list                list detected devices as a table
  --doctor              run environment diagnostics
  --stop                kill all running scrcpy sessions
  --forget              clear local ADB keys & stop server (full reset)
  --install             symlink self into ~/.local/bin and add to PATH
  --help, --version     self-explanatory

${B}filtering${R}:
  --only <pattern>      run ONLY matching devices (serial or model)
  --exclude <pattern>   EXCLUDE matching devices (serial or model)
  --per-device <serial>=<args>  pass custom args to scrcpy for a specific device

${B}customization${R}:
  --scrcpy-args="..."   pass custom args to scrcpy (e.g. "--turn-screen-off")

${B}env${R}:
  SCRCPY_BIN, SCRCPY_MAX_SIZE, SCRCPY_BITRATE, SCRCPY_SHORTCUT_MOD
  SCRCPY_AUDIO (0|1), SCRCPY_AUDIO_SOURCE (output|mic|playback)
  SCRCPY_MAX_FPS (default: unlimited), SCRCPY_CODEC (h264|h265|av1)

${B}requirements${R}:
  adb (android-tools), scrcpy >=1.22, curl, bash >=4.2
  Audio requires Android 11+ (API 30+); on Android 11 the screen must be unlocked.
${B}supported pm${R}: apt-get · dnf · pacman · zypper
EOF
}

# ── deps ──────────────────────────────────────────────────────────────
pkg_install() {
    local p=$1
    if   command -v apt-get &>/dev/null; then sudo apt-get install -y "$p"
    elif command -v dnf     &>/dev/null; then sudo dnf install -y "$p"
    elif command -v pacman  &>/dev/null; then sudo pacman -S --noconfirm "$p"
    elif command -v zypper  &>/dev/null; then sudo zypper install -y "$p"
    else die "no supported package manager; install '$p' manually" $EXIT_ERR_DEP
    fi
}

need() {
    local bin=$1 pkg=${2:-$1}
    if command -v "$bin" &>/dev/null; then ok "$bin"
    else warn "$bin missing → install $pkg"; pkg_install "$pkg" || die "install $pkg failed" $EXIT_ERR_DEP
    fi
}

locate_scrcpy() {
    if [[ -n "${SCRCPY_BIN:-}" && -x "$SCRCPY_BIN" ]]; then echo "$SCRCPY_BIN"; return 0; fi
    local d
    for d in \
        "$HOME"/scrcpy/scrcpy-linux-*/scrcpy \
        "$HOME"/scrcpy-linux-*/scrcpy \
        ./scrcpy-linux-*/scrcpy \
        ./scrcpy
    do
        [[ -x "$d" ]] && { echo "$d"; return 0; }
    done
    if command -v scrcpy &>/dev/null; then command -v scrcpy; return 0; fi
    return 1
}

ensure_scrcpy() {
    if SCRCPY=$(locate_scrcpy); then ok "scrcpy → $SCRCPY"; return; fi
    warn "scrcpy not found — downloading static build"
    local arch url tmp d
    arch=$(uname -m)
    case "$arch" in
        x86_64)  url="https://github.com/Genymobile/scrcpy/releases/latest/download/scrcpy-linux-x86_64-v5.0.1.tar.gz" ;;
        aarch64) url="https://github.com/Genymobile/scrcpy/releases/latest/download/scrcpy-linux-aarch64-v5.0.1.tar.gz" ;;
        *)       die "unsupported arch: $arch" $EXIT_ERR_DEP ;;
    esac
    command -v curl &>/dev/null || pkg_install curl
    tmp=$(mktemp -d)
    curl -fL "$url" -o "$tmp/scrcpy.tar.gz" || die "download failed" $EXIT_ERR_DEP
    tar -xzf "$tmp/scrcpy.tar.gz" -C "$tmp" || die "extract failed" $EXIT_ERR_DEP
    d=$(find "$tmp" -maxdepth 1 -type d -name 'scrcpy-linux-*' | head -1)
    [[ -z "$d" ]] && die "extracted dir not found" $EXIT_ERR_DEP
    mkdir -p "$HOME/scrcpy"
    rm -rf "$HOME/scrcpy/$(basename "$d")"
    mv "$d" "$HOME/scrcpy/"
    SCRCPY="$HOME/scrcpy/$(basename "$d")/scrcpy"
    [[ -x "$SCRCPY" ]] || die "scrcpy binary missing after extract" $EXIT_ERR_DEP
    ok "scrcpy → $SCRCPY"
}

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

    # base flags
    version_ge "$ver" "1.22" && f+=(--no-audio)
    f+=(--max-size="${SCRCPY_MAX_SIZE:-1280}")
    if version_ge "$ver" "2.0"; then
        f+=(--video-bit-rate="${SCRCPY_BITRATE:-4M}")
    else
        f+=(--bit-rate="${SCRCPY_BITRATE:-4M}")
    fi
    [[ -n "${SCRCPY_SHORTCUT_MOD:-}" ]] && f+=(--shortcut-mod="${SCRCPY_SHORTCUT_MOD}")

    # frame rate & codec (new)
    [[ -n "${SCRCPY_MAX_FPS:-}" ]] && f+=(--max-fps="${SCRCPY_MAX_FPS}")
    if [[ -n "${SCRCPY_CODEC:-}" ]]; then
        if version_ge "$ver" "1.22"; then
            f+=(--video-codec="${SCRCPY_CODEC}")
        else
            warn "scrcpy $ver < 1.22 — --video-codec not supported" >&2
        fi
    fi
    [[ "${PRINT_FPS:-0}" -eq 1 ]] && f+=(--print-fps)

    # audio flags (override base --no-audio if enabled)
    local enable_audio="${SCRCPY_AUDIO:-0}"
    local audio_src="${SCRCPY_AUDIO_SOURCE:-output}"
    if [[ "$enable_audio" -eq 1 ]]; then
        if version_ge "$ver" "1.22"; then
            # remove the default --no-audio if present
            local -a tmp=()
            local item
            for item in "${f[@]}"; do [[ "$item" == "--no-audio" ]] && continue; tmp+=("$item"); done
            f=("${tmp[@]}")
            f+=(--audio-source="$audio_src")
        else
            warn "scrcpy $ver < 1.22 — audio not supported, ignoring --audio" >&2
        fi
    fi

    # per-device overrides
    if [[ -n "$serial" && -n "${PER_DEVICE_ARGS[$serial]:-}" ]]; then
        local -a dev_args=( ${PER_DEVICE_ARGS[$serial]} )
        f+=("${dev_args[@]}")
    fi

    # global extra args
    if [[ -n "${SCRCPY_EXTRA_ARGS:-}" ]]; then
        local -a user_args=( ${SCRCPY_EXTRA_ARGS} )
        f+=("${user_args[@]}")
    fi

    printf '%s\n' "${f[@]}"
}

# ── devices ───────────────────────────────────────────────────────────
wlan_ip_of() {
    adb -s "$1" shell ip route 2>/dev/null \
        | awk '/wlan/ {for(i=1;i<=NF;i++) if($i=="src"){print $(i+1);exit}}'
}
list_usb()  { adb devices | awk 'NR>1 && $2=="device" && $1 !~ /:/ {print $1}'; }
list_wifi() { adb devices | awk 'NR>1 && $2=="device" && $1 ~  /:/  {print $1}'; }

promote_usb() {
    local s=$1 ip
    ip=$(wlan_ip_of "$s")
    if [[ -z "$ip" ]]; then warn "$s: no wlan ip" >&2; return 1; fi
    log "promote $s → $ip:5555" >&2
    adb -s "$s" tcpip 5555 &>/dev/null || true
    sleep 0.7
    adb connect "$ip:5555" &>/dev/null || { warn "connect $ip failed" >&2; return 1; }
    echo "$ip:5555"
}

gateway_probe() {
    local gw
    gw=$(ip route 2>/dev/null | awk '/default/ {print $3; exit}')
    [[ -z "$gw" ]] && return 1
    log "no devices; probing gateway $gw:5555" >&2
    adb connect "$gw:5555" &>/dev/null || return 1
    sleep 1
    if adb devices | awk 'NR>1 {print $1 " " $2}' | grep -q "^$gw:5555 device$"; then
        echo "$gw:5555"
    else
        warn "Gateway $gw is not an ADB device (or unauthorized)" >&2
        adb disconnect "$gw:5555" &>/dev/null || true
        return 1
    fi
}

collect_targets() {
    local usb=() wifi=() tgt=()
    mapfile -t usb  < <(list_usb)
    mapfile -t wifi < <(list_wifi)
    local s w t existing_ip dup
    for s in "${usb[@]}"; do
        w=$(promote_usb "$s" 2>/dev/null) && tgt+=("$w")
    done
    for w in "${wifi[@]}"; do
        existing_ip="${w%:*}"; [[ -z "$existing_ip" ]] && continue
        dup=0
        for t in "${tgt[@]}"; do [[ "${t%:*}" == "$existing_ip" ]] && { dup=1; break; }; done
        (( dup == 0 )) && tgt+=("$w")
    done
    if [[ ${#tgt[@]} -eq 0 ]]; then
        w=$(gateway_probe) && tgt+=("$w")
    fi
    declare -A seen=(); local out=() d
    for d in "${tgt[@]}"; do [[ -n "${seen[$d]:-}" ]] && continue; seen[$d]=1; out+=("$d"); done
    (( ${#out[@]} == 0 )) && return 1
    printf '%s\n' "${out[@]}"
}

# ── doctor & list ─────────────────────────────────────────────────────
do_doctor() {
    banner
    log "environment diagnostics"
    local ok_cnt=0 fail_cnt=0

    if command -v adb &>/dev/null; then
        ok "adb: $(adb --version | head -n1)"
        ok_cnt=$((ok_cnt+1))
    else
        warn "adb: NOT FOUND"
        fail_cnt=$((fail_cnt+1))
    fi

    if SCRCPY=$(locate_scrcpy); then
        ok "scrcpy: $(scrcpy_version) ($SCRCPY)"
        ok_cnt=$((ok_cnt+1))
    else
        warn "scrcpy: NOT FOUND"
        fail_cnt=$((fail_cnt+1))
    fi

    if [[ -f /etc/udev/rules.d/51-android.rules ]] || [[ -f /etc/udev/rules.d/51-android.rules.d/51-android.rules ]]; then
        ok "udev rules: found"
        ok_cnt=$((ok_cnt+1))
    else
        warn "udev rules: MISSING (run: sudo apt install android-sdk-platform-tools-common)"
        fail_cnt=$((fail_cnt+1))
    fi

    adb start-server &>/dev/null || true
    local devs
    devs=$(adb devices | grep -v "List of devices" | grep -v "^$" || true)
    if [[ -n "$devs" ]]; then
        ok "devices: $(echo "$devs" | wc -l) found"
        ok_cnt=$((ok_cnt+1))
    else
        warn "devices: NONE (plug USB or check Wi-Fi)"
        fail_cnt=$((fail_cnt+1))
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
    if ! command -v adb &>/dev/null; then
        die "adb is not installed" $EXIT_ERR_DEP
    fi
    adb start-server &>/dev/null || true
    
    printf "%s%-25s %-20s %s%s\n" "$B" "SERIAL" "MODEL" "CONNECTION" "$R"
    printf "%s───────────────────────── ──────────────────── ────────────%s\n" "$DIM" "$R"
    
    adb devices -l | awk 'NR>1 && $2=="device" {
        serial=$1;
        model="unknown";
        conn=(serial ~ /:/) ? "tcpip" : "usb";
        for(i=3; i<=NF; i++) {
            if($i ~ /^model:/) { model=substr($i, 7) }
        }
        printf "%-25s %-20s %s\n", serial, model, conn
    }'
}

# ── launch ────────────────────────────────────────────────────────────
launch_all() {
    local pids=() i=0 dev logf ver
    ver=$(scrcpy_version)
    version_ge "${ver:-0}" "2.0" || warn "scrcpy $ver < 2.0 — camera mode unavailable"

    rm -f "$LOG_DIR/scrcpy-multi.pids"
    for dev in "$@"; do
        i=$((i+1))
        logf="$LOG_DIR/scrcpy-multi-$i.log"
        : > "$logf"

        local -a extra=()
        while IFS= read -r line; do [[ -n "$line" ]] && extra+=("$line"); done < <(build_scrcpy_flags "$dev")

        log_stdout "spawn [$i] $dev  →  $logf"
        "$SCRCPY" -s "$dev" \
            --window-title "phone-$i" \
            ${extra[@]+"${extra[@]}"} \
            >"$logf" 2>&1 &
        pids+=("$!")
        printf '%s %s\n' "$!" "$logf" >> "$LOG_DIR/scrcpy-multi.pids"
    done
    sleep 2
    local alive=0 k
    for k in "${!pids[@]}"; do
        if kill -0 "${pids[$k]}" 2>/dev/null; then
            alive=$((alive+1))
        else
            warn "session $((k+1)) DIED — log tail:"
            sed 's/^/    /' "$LOG_DIR/scrcpy-multi-$((k+1)).log" | tail -15 || true
        fi
    done
    (( alive == 0 )) && die "all sessions died — see logs above" $EXIT_ERR_CONN
    ok "$alive session(s) live"
    show_controls
    trap 'kill "${pids[@]}" 2>/dev/null || true; wait 2>/dev/null || true; exit 0' INT TERM
    wait
}

# ── watch mode ────────────────────────────────────────────────────────
do_watch() {
    local interval=${1:-3}
    need adb
    ensure_scrcpy

    declare -A active=()
    local counter=0 w

    trap 'printf "\n"; ok "watch stopped"; exit 0' INT TERM
    log "watch mode — ${interval}s interval, ctrl-c to stop"
    show_controls

    while true; do
        local -a current=() uniq=()
        local s
        for s in $(list_usb); do
            w=$(promote_usb "$s" 2>/dev/null) && current+=("$w")
        done
        while IFS= read -r w; do [[ -n "$w" ]] && current+=("$w"); done < <(list_wifi)

        declare -A seen=()
        for w in "${current[@]}"; do
            [[ -n "${seen[$w]:-}" ]] && continue
            seen[$w]=1; uniq+=("$w")
        done

        for w in "${uniq[@]}"; do
            if [[ -z "${active[$w]:-}" ]]; then
                counter=$((counter+1))
                ok "new device: $w  →  session $counter"
                local logf="$LOG_DIR/scrcpy-multi-w$counter.log"
                : > "$logf"
                local -a extra=()
                while IFS= read -r line; do [[ -n "$line" ]] && extra+=("$line"); done < <(build_scrcpy_flags "$w")
                "$SCRCPY" -s "$w" \
                    --window-title "phone-$counter" \
                    ${extra[@]+"${extra[@]}"} \
                    >"$logf" 2>&1 &
                active[$w]=$!
            fi
        done

        for w in "${!active[@]}"; do
            local found=0 t
            for t in "${uniq[@]}"; do [[ "$t" == "$w" ]] && { found=1; break; }; done
            if (( found == 0 )); then
                warn "gone: $w"
                unset "active[$w]"
            fi
        done

        sleep "$interval"
    done
}

# ── pair / connect ────────────────────────────────────────────────────
do_pair() {
    log "wireless pairing (Android 11+)"
    echo
    warn "on the phone first:"
    printf '    Settings → System → Developer options → Wireless debugging\n'
    printf '    → Pair device with pairing code\n'
    echo
    local endpoints
    endpoints=$(adb mdns services 2>/dev/null | awk '/_adb-tls-pairing/ {print $NF}' || true)
    if [[ -n "$endpoints" ]]; then
        ok "mDNS discovered pairing endpoints:"
        printf '%s\n' "$endpoints" | sed 's/^/    /'
    else
        warn "mDNS ничего не нашёл — введи вручную"
    fi
    echo
    log "запускаю adb pair (интерактивно)"
    if adb pair; then
        ok "paired"
        echo
        warn "теперь возьми IP:PORT из раздела 'IP address & Port' на телефоне"
        warn "и выполни:  $SELF --connect <IP:PORT>"
    else
        die "pairing failed" $EXIT_ERR_CONN
    fi
}

do_pair_qr() {
    if ! command -v adb-wifi-qr &>/dev/null; then
        warn "adb-wifi-qr не найден — установи: pip install adb-wifi-qr"
        exit $EXIT_ERR_DEP
    fi
    log "QR-спаривание (Android 11+)"
    if adb-wifi-qr --connect; then
        ok "спарено и подключено по QR"
    else
        warn "QR-спаривание не удалось"
        exit $EXIT_ERR_CONN
    fi
}

do_connect() {
    local addr=$1
    [[ -z "$addr" ]] && die "usage: $SELF --connect <IP>:<PORT>" $EXIT_ERR_DEP
    log "connecting to $addr"
    adb connect "$addr" || die "connect failed" $EXIT_ERR_CONN
    ok "connected — run: $SELF"
}

# ── logs ──────────────────────────────────────────────────────────────
do_logs() {
    local n=${1:-}
    if [[ -n "$n" ]]; then
        local f="$LOG_DIR/scrcpy-multi-$n.log"
        [[ -f "$f" ]] || die "no log for session $n" $EXIT_ERR_DEP
        tail -f "$f"
    else
        shopt -s nullglob
        local files=("$LOG_DIR"/scrcpy-multi-*.log)
        shopt -u nullglob
        (( ${#files[@]} == 0 )) && die "no logs yet" $EXIT_ERR_DEP
        tail -f "${files[@]}"
    fi
}

# ── forget / install ──────────────────────────────────────────────────
do_forget() {
    log "clearing local adb keys and stopping server"
    rm -f "$HOME/.android/adbkey" "$HOME/.android/adbkey.pub"
    adb kill-server &>/dev/null || true
    ok "local ADB keys removed. Server stopped."
    warn "to also revoke trust on the phone:"
    printf '    Settings → System → Developer options → Revoke USB debugging authorizations\n'
}

do_install() {
    local src rc
    src=$(realpath "$0")
    mkdir -p "$INSTALL_DIR"
    ln -sf "$src" "$INSTALL_DIR/$INSTALL_NAME"
    ok "symlink: $INSTALL_DIR/$INSTALL_NAME → $src"
    if ! echo ":$PATH:" | grep -q ":$INSTALL_DIR:"; then
        warn "$INSTALL_DIR не в PATH"
        rc="$HOME/.bashrc"
        if ! grep -q 'local/bin' "$rc" 2>/dev/null; then
            printf 'export PATH="$HOME/.local/bin:$PATH"\n' >> "$rc"
            ok "добавил в $rc — выполни: source $rc"
        fi
    else
        ok "PATH уже содержит $INSTALL_DIR"
    fi
    ok "готово — запускай из любого места: $INSTALL_NAME"
}

# ── main ──────────────────────────────────────────────────────────────
main() {
    local only_pat=""
    local exclude_pat=""
    declare -gA PER_DEVICE_ARGS=()

    # Pre-parse arguments
    local -a raw_args=("$@")
    local -a filtered_args=()
    local i=0
    while (( i < ${#raw_args[@]} )); do
        case "${raw_args[$i]}" in
            --audio)        SCRCPY_AUDIO=1; i=$((i+1)) ;;
            --no-audio)     SCRCPY_AUDIO=0; i=$((i+1)) ;;
            --audio-source) SCRCPY_AUDIO_SOURCE="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --fps)          PRINT_FPS=1; i=$((i+1)) ;;
            --only)         only_pat="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --exclude)      exclude_pat="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --scrcpy-args=*) SCRCPY_EXTRA_ARGS="${raw_args[$i]#*=}"; i=$((i+1)) ;;
            --scrcpy-args)   SCRCPY_EXTRA_ARGS="${raw_args[$((i+1))]:-}"; i=$((i+2)) ;;
            --per-device)   
                local pair="${raw_args[$((i+1))]:-}"
                local serial="${pair%%=*}"
                local args="${pair#*=}"
                if [[ -n "$serial" && -n "$args" ]]; then
                    PER_DEVICE_ARGS["$serial"]="$args"
                fi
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
        --forget)     need adb; do_forget; exit $EXIT_OK ;;
        --pair)       need adb; adb start-server &>/dev/null || true; do_pair; exit $EXIT_OK ;;
        --pair-qr)    need adb; do_pair_qr; exit $EXIT_OK ;;
        --connect)    shift; need adb; do_connect "${1:-}"; exit $EXIT_OK ;;
        --logs)       shift; do_logs "${1:-}"; exit $EXIT_OK ;;
        --watch)      shift; do_watch "${1:-3}"; exit $EXIT_OK ;;
        --stop)
            if [[ -f "$LOG_DIR/scrcpy-multi.pids" ]]; then
                while read -r pid _; do kill "$pid" 2>/dev/null || true; done < "$LOG_DIR/scrcpy-multi.pids"
                rm -f "$LOG_DIR/scrcpy-multi.pids"
                ok "killed"
            else
                pkill -f 'scrcpy.*-s' && ok "killed" || warn "nothing to kill"
            fi
            exit $EXIT_OK
            ;;
        "") : ;;
        *)  die "unknown flag: $1 (try --help)" $EXIT_ERR_DEP ;;
    esac

    banner
    log "checking dependencies"
    need adb
    ensure_scrcpy
    adb start-server &>/dev/null || true

    log "scanning devices"
    local -a targets=()
    while IFS= read -r line; do [[ -n "$line" ]] && targets+=("$line"); done < <(collect_targets) || true

    if [[ ${#targets[@]} -eq 0 ]]; then
        die "no devices found — plug in USB or join phone's hotspot" $EXIT_ERR_NO_DEVICE
    fi

    # Filter by only/exclude
    local -a filtered_targets=()
    local t
    for t in "${targets[@]}"; do
        local model
        model=$(adb -s "$t" shell getprop ro.product.model 2>/dev/null | tr -d '\r' || true)
        
        if [[ -n "$only_pat" ]]; then
            if ! [[ "$t" =~ $only_pat || "$model" =~ $only_pat ]]; then continue; fi
        fi
        if [[ -n "$exclude_pat" ]]; then
            if [[ "$t" =~ $exclude_pat || "$model" =~ $exclude_pat ]]; then continue; fi
        fi
        filtered_targets+=("$t")
    done

    if [[ ${#filtered_targets[@]} -eq 0 ]]; then
        die "no devices matched --only/--exclude filters" $EXIT_ERR_NO_DEVICE
    fi

    ok "targets (${#filtered_targets[@]}):"
    local idx=0
    for t in "${filtered_targets[@]}"; do 
        idx=$((idx+1))
        printf '    %s[%d]%s %s\n' "$DIM" "$idx" "$R" "$t"
    done

    launch_all "${filtered_targets[@]}"
}

main "$@"