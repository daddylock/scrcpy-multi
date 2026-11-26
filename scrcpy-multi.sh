#!/usr/bin/env bash
#
# scrcpy-multi — wireless android mirror driver
# https://github.com/daddylock/scrcpy-multi
#
set -euo pipefail

readonly SELF="$(basename "$0")"
readonly VERSION="1.2.0"
readonly INSTALL_DIR="$HOME/.local/bin"
readonly INSTALL_NAME="scrcpy-multi"
readonly LOG_DIR="${TMPDIR:-/tmp}"

# ── ui ────────────────────────────────────────────────────────────────
R=$'\033[0m'; B=$'\033[1m'; DIM=$'\033[2m'
RED=$'\033[31m'; GRN=$'\033[32m'; YEL=$'\033[33m'; CYN=$'\033[36m'; MAG=$'\033[35m'

log()        { printf '%s[*]%s %s\n' "$CYN" "$R" "$*" >&2; }
log_stdout() { printf '%s[*]%s %s\n' "$CYN" "$R" "$*"; }
ok()         { printf '%s[+]%s %s\n' "$GRN" "$R" "$*"; }
warn()       { printf '%s[!]%s %s\n' "$YEL" "$R" "$*" >&2; }
die()        { printf '%s[x]%s %s\n' "$RED" "$R" "$*" >&2; exit 1; }

banner() {
    printf '%s' "$MAG"
    cat <<'EOF'
    ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
    █  scrcpy-multi  ·  wireless android  █
    █  mirror driver                v1.2.0 █
    ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
EOF
    printf '%s\n\n' "$R"
}

usage() {
    cat <<EOF
${B}usage${R}: $SELF [flag]

  (none)      scan devices, promote USB → Wi-Fi, launch scrcpy
  --install   symlink self into ~/.local/bin and add to PATH if needed
  --list      list detected devices and exit
  --stop      kill all running scrcpy sessions
  --help      this text
  --version   print version

${B}env${R}:
  SCRCPY_BIN         path to scrcpy binary (default: auto-detect)
  SCRCPY_MAX_SIZE    long-edge resolution cap (default: 1280)
  SCRCPY_BITRATE     video bitrate (default: 4M)

${B}requirements${R}:
  adb                android-tools / android-platform-tools
  scrcpy             >=1.22 (2.0+ recommended; static build auto-downloaded)
  curl               used by auto-download of static scrcpy
  bash >= 4.2        for mapfile / declare -A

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
    else die "no supported package manager; install '$p' manually"
    fi
}

need() {
    local bin=$1 pkg=${2:-$1}
    if command -v "$bin" &>/dev/null; then
        ok "$bin"
    else
        warn "$bin missing → install $pkg"
        pkg_install "$pkg" || die "install $pkg failed"
    fi
}

locate_scrcpy() {
    # 1. explicit override
    if [[ -n "${SCRCPY_BIN:-}" && -x "$SCRCPY_BIN" ]]; then
        echo "$SCRCPY_BIN"; return 0
    fi
    # 2. static builds (v2+) in common places — priority over $PATH
    local d
    for d in \
        "$HOME"/scrcpy/scrcpy-linux-*/scrcpy \
        "$HOME"/scrcpy-linux-*/scrcpy \
        "$HOME"/.local/share/scrcpy-linux-*/scrcpy \
        ./scrcpy-linux-*/scrcpy \
        ./scrcpy
    do
        [[ -x "$d" ]] && { echo "$d"; return 0; }
    done
    # 3. whatever's in PATH (may be old apt build)
    if command -v scrcpy &>/dev/null; then
        command -v scrcpy; return 0
    fi
    return 1
}

ensure_scrcpy() {
    if SCRCPY=$(locate_scrcpy); then
        ok "scrcpy → $SCRCPY"
        return
    fi
    warn "scrcpy not found"
    warn "downloading static build from GitHub releases"
    local arch url tmp d
    arch=$(uname -m)
    case "$arch" in
        x86_64)  url="https://github.com/Genymobile/scrcpy/releases/latest/download/scrcpy-linux-x86_64-v5.0.1.tar.gz" ;;
        aarch64) url="https://github.com/Genymobile/scrcpy/releases/latest/download/scrcpy-linux-aarch64-v5.0.1.tar.gz" ;;
        *)       die "unsupported arch: $arch" ;;
    esac
    command -v curl &>/dev/null || pkg_install curl
    tmp=$(mktemp -d)
    curl -fL "$url" -o "$tmp/scrcpy.tar.gz" || die "download failed"
    tar -xzf "$tmp/scrcpy.tar.gz" -C "$tmp" || die "extract failed"
    d=$(find "$tmp" -maxdepth 1 -type d -name 'scrcpy-linux-*' | head -1)
    [[ -z "$d" ]] && die "extracted dir not found"
    mkdir -p "$HOME/scrcpy"
    rm -rf "$HOME/scrcpy/$(basename "$d")"
    mv "$d" "$HOME/scrcpy/"
    SCRCPY="$HOME/scrcpy/$(basename "$d")/scrcpy"
    [[ -x "$SCRCPY" ]] || die "scrcpy binary missing after extract"
    ok "scrcpy → $SCRCPY"
}

# ── version-aware flags ───────────────────────────────────────────────
scrcpy_version() {
    "$SCRCPY" --version 2>/dev/null \
        | awk 'NR==1 {for(i=1;i<=NF;i++) if($i ~ /^[0-9]+\.[0-9]+/) {print $i; exit}}'
}

version_ge() {
    # version_ge A B → success if A >= B
    printf '%s\n%s\n' "$2" "$1" | sort -V -C
}

scrcpy_flags() {
    local ver
    ver=$(scrcpy_version)
    [[ -z "$ver" ]] && ver="0.0.0"

    local -a f=()
    version_ge "$ver" "1.22" && f+=(--no-audio)
    f+=(--max-size="${SCRCPY_MAX_SIZE:-1280}")

    if version_ge "$ver" "2.0"; then
        f+=(--video-bit-rate="${SCRCPY_BITRATE:-4M}")
    else
        f+=(--bit-rate="${SCRCPY_BITRATE:-4M}")
    fi

    printf '%s\n' "${f[@]}"
}

# legacy alias
extra_flags() { scrcpy_flags; }

# ── devices ───────────────────────────────────────────────────────────
wlan_ip_of() {
    adb -s "$1" shell ip route 2>/dev/null \
        | awk '/wlan/ {for(i=1;i<=NF;i++) if($i=="src"){print $(i+1);exit}}'
}

list_usb()  { adb devices | awk 'NR>1 && $2=="device" && $1 !~ /:/ {print $1}'; }
list_wifi() { adb devices | awk 'NR>1 && $2=="device" && $1 ~  /:/  {print $1}'; }

# echoes "<ip>:5555" on stdout; ALL logs go to stderr — MUST stay clean
promote_usb() {
    local s=$1 ip
    ip=$(wlan_ip_of "$s")
    if [[ -z "$ip" ]]; then
        warn "$s: no wlan ip (not on wifi?)" >&2
        return 1
    fi
    log "promote $s → $ip:5555" >&2
    adb -s "$s" tcpip 5555 &>/dev/null || true
    sleep 0.7
    adb connect "$ip:5555" &>/dev/null || { warn "adb connect $ip failed" >&2; return 1; }
    echo "$ip:5555"
}

# echoes "<ip>:5555" on stdout; logs to stderr
gateway_probe() {
    local gw
    gw=$(ip route 2>/dev/null | awk '/default/ {print $3; exit}')
    [[ -z "$gw" ]] && return 1
    log "no devices; probing gateway $gw:5555" >&2
    adb connect "$gw:5555" &>/dev/null || return 1
    echo "$gw:5555"
}

collect_targets() {
    local usb=() wifi=() tgt=()
    mapfile -t usb  < <(list_usb)
    mapfile -t wifi < <(list_wifi)

    local s w t existing_ip dup
    for s in "${usb[@]}"; do
        if w=$(promote_usb "$s"); then
            tgt+=("$w")
        fi
    done

    # merge already-connected wifi targets, skip ones we just promoted
    for w in "${wifi[@]}"; do
        existing_ip="${w%:*}"
        [[ -z "$existing_ip" ]] && continue
        dup=0
        for t in "${tgt[@]}"; do
            [[ "${t%:*}" == "$existing_ip" ]] && { dup=1; break; }
        done
        (( dup == 0 )) && tgt+=("$w")
    done

    if [[ ${#tgt[@]} -eq 0 ]]; then
        if w=$(gateway_probe); then
            tgt+=("$w")
        fi
    fi

    declare -A seen=()
    local out=() d
    for d in "${tgt[@]}"; do
        [[ -n "${seen[$d]:-}" ]] && continue
        seen[$d]=1
        out+=("$d")
    done
    (( ${#out[@]} == 0 )) && return 1
    printf '%s\n' "${out[@]}"
}

# ── launch ────────────────────────────────────────────────────────────
launch_all() {
    local pids=() i=0 dev logf pid ver
    local -a extra=()
    while IFS= read -r line; do
        [[ -n "$line" ]] && extra+=("$line")
    done < <(scrcpy_flags)

    ver=$(scrcpy_version)
    if ! version_ge "${ver:-0}" "2.0"; then
        warn "scrcpy ${ver:-unknown} < 2.0 — camera mode unavailable, mirror only"
    fi

    rm -f "$LOG_DIR/scrcpy-multi.pids"

    for dev in "$@"; do
        i=$((i+1))
        logf="$LOG_DIR/scrcpy-multi-$i.log"
        : > "$logf"
        log_stdout "spawn [$i] $dev  →  $logf"
        "$SCRCPY" -s "$dev" \
            --window-title "phone-$i" \
            ${extra[@]+"${extra[@]}"} \
            >"$logf" 2>&1 &
        pid=$!
        pids+=("$pid")
        printf '%s %s\n' "$pid" "$logf" >> "$LOG_DIR/scrcpy-multi.pids"
    done

    sleep 2

    local alive=0 k
    for k in "${!pids[@]}"; do
        if ! kill -0 "${pids[$k]}" 2>/dev/null; then
            warn "session $((k+1)) DIED — log tail:"
            sed 's/^/    /' "$LOG_DIR/scrcpy-multi-$((k+1)).log" | tail -15 || true
        else
            alive=$((alive+1))
        fi
    done

    (( alive == 0 )) && die "all sessions died — see logs above"

    ok "$alive session(s) live"
    ok "logs: $LOG_DIR/scrcpy-multi-N.log"
    ok "kill: $INSTALL_NAME --stop  (или Ctrl-C)"

    trap 'kill "${pids[@]}" 2>/dev/null || true; wait 2>/dev/null || true; exit 0' INT TERM
    wait
}

# ── install ───────────────────────────────────────────────────────────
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
            ok "добавил в $rc"
            ok "выполни: source $rc  (или перезайди)"
        fi
    else
        ok "PATH уже содержит $INSTALL_DIR"
    fi
    ok "готово — запускай из любого места: $INSTALL_NAME"
}

# ── main ──────────────────────────────────────────────────────────────
main() {
    case "${1:-}" in
        -h|--help)    usage; exit 0 ;;
        -v|--version) printf '%s %s\n' "$SELF" "$VERSION"; exit 0 ;;
        --install)    do_install; exit 0 ;;
        --stop)
            if [[ -f "$LOG_DIR/scrcpy-multi.pids" ]]; then
                while read -r pid _; do
                    kill "$pid" 2>/dev/null || true
                done < "$LOG_DIR/scrcpy-multi.pids"
                rm -f "$LOG_DIR/scrcpy-multi.pids"
                ok "killed"
            else
                pkill -f 'scrcpy.*-s' && ok "killed" || warn "nothing to kill"
            fi
            exit 0
            ;;
        --list)
            adb start-server &>/dev/null || true
            printf '%s── usb ──%s\n' "$DIM" "$R";  list_usb
            printf '%s── wifi ──%s\n' "$DIM" "$R"; list_wifi
            exit 0
            ;;
        "") : ;;
        *)  die "unknown flag: $1 (try --help)" ;;
    esac

    banner
    log "checking dependencies"
    need adb
    if [[ ! -f /etc/udev/rules.d/51-android.rules ]] && command -v apt-get &>/dev/null; then
        sudo apt-get install -y android-sdk-platform-tools-common &>/dev/null || true
    fi
    ensure_scrcpy
    command -v curl &>/dev/null || need curl

    adb start-server &>/dev/null || true

    log "scanning devices"
    local -a targets=()
    while IFS= read -r line; do
        [[ -n "$line" ]] && targets+=("$line")
    done < <(collect_targets) || true

    [[ ${#targets[@]} -eq 0 ]] && die "no devices found — подключи USB или зайди в хотспот телефона"

    ok "targets (${#targets[@]}):"
    local i=0 t
    for t in "${targets[@]}"; do
        i=$((i+1))
        printf '    %s[%d]%s %s\n' "$DIM" "$i" "$R" "$t"
    done

    launch_all "${targets[@]}"
}

main "$@"
