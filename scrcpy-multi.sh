#!/usr/bin/env bash
#
# scrcpy-multi — wireless android mirror driver
#
#   auto-detects devices, promotes USB → Wi-Fi, spawns one scrcpy
#   session per device. no phone app, no root, no bullshit.
#
#   https://github.com/daddylock/scrcpy-multi
#

set -euo pipefail

readonly SELF="$(basename "$0")"
readonly VERSION="1.0.0"

# ── ui ─────────────────────────────────────────────────────────────────
readonly R=$'\033[0m'  B=$'\033[1m'  DIM=$'\033[2m'
readonly RED=$'\033[31m'  GRN=$'\033[32m'  YEL=$'\033[33m'  CYN=$'\033[36m'  MAG=$'\033[35m'

log()  { printf '%s[*]%s %s\n'    "$CYN" "$R" "$*"; }
ok()   { printf '%s[+]%s %s\n'    "$GRN" "$R" "$*"; }
warn() { printf '%s[!]%s %s\n'    "$YEL" "$R" "$*" >&2; }
die()  { printf '%s[x]%s %s\n'    "$RED" "$R" "$*" >&2; exit 1; }

banner() {
    printf '%s' "$MAG"
    cat <<'EOF'
    ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
    █  scrcpy-multi  ·  wireless android  █
    █  mirror driver                v1.0.0 █
    ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
EOF
    printf '%s\n' "$R"
}

usage() {
    cat <<EOF
${B}usage${R}: $SELF [flag]

  (none)      scan devices, promote USB → Wi-Fi, launch scrcpy
  --list      list detected devices and exit
  --stop      kill all running scrcpy sessions
  --help      this text
  --version   print version

${B}env${R}:
  SCRCPY_BIN         path to scrcpy binary (default: auto-detect)
  SCRCPY_MAX_SIZE    long-edge resolution cap (default: 1280)
  SCRCPY_BITRATE     video bitrate (default: 4M)
EOF
}

# ── deps ───────────────────────────────────────────────────────────────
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
    if command -v "$bin" &>/dev/null; then ok "$bin"
    else warn "$bin missing → install $pkg"; pkg_install "$pkg" || die "install $pkg failed"
    fi
}

locate_scrcpy() {
    [[ -n "${SCRCPY_BIN:-}" && -x "$SCRCPY_BIN" ]] && { echo "$SCRCPY_BIN"; return 0; }
    command -v scrcpy &>/dev/null && { command -v scrcpy; return 0; }
    local d
    for d in ./scrcpy ./scrcpy-linux-* ../scrcpy-linux-*; do
        [[ -x "$d/scrcpy" ]] && { echo "$d/scrcpy"; return 0; }
    done
    return 1
}

ensure_scrcpy() {
    if SCRCPY=$(locate_scrcpy); then ok "scrcpy → $SCRCPY"; return; fi
    warn "scrcpy not found"
    warn "apt ships 1.25 (no camera, no --no-audio). static build preferred."
    read -rp "  install apt scrcpy anyway? [Y/n] " a
    [[ "$a" =~ ^[Nn]$ ]] && die "scrcpy required"
    pkg_install scrcpy || die "install failed"
    SCRCPY=$(locate_scrcpy) || die "scrcpy still missing"
    ok "scrcpy → $SCRCPY"
}

# ── devices ────────────────────────────────────────────────────────────
wlan_ip_of() {  # $1 = adb serial
    adb -s "$1" shell ip route 2>/dev/null \
        | awk '/wlan/ {for(i=1;i<=NF;i++) if($i=="src"){print $(i+1);exit}}'
}

list_usb()  { adb devices | awk 'NR>1 && $2=="device" && $1 !~ /:/ {print $1}'; }
list_wifi() { adb devices | awk 'NR>1 && $2=="device" && $1 ~  /:/  {print $1}'; }

promote_usb() {  # $1 = usb serial → echoes "<ip>:5555" on success
    local s=$1 ip
    ip=$(wlan_ip_of "$s")
    [[ -z "$ip" ]] && return 1
    log "promote $s → $ip:5555"
    adb -s "$s" tcpip 5555 &>/dev/null || true
    sleep 0.5
    adb connect "$ip:5555" >/dev/null 2>&1 || return 1
    echo "$ip:5555"
}

gateway_probe() {
    local gw
    gw=$(ip route 2>/dev/null | awk '/default/ {print $3; exit}')
    [[ -z "$gw" ]] && return 1
    log "no devices; probing gateway $gw:5555"
    adb connect "$gw:5555" >/dev/null 2>&1 || return 1
    echo "$gw:5555"
}

collect_targets() {
    local usb=() wifi=() targets=()
    mapfile -t usb  < <(list_usb)
    mapfile -t wifi < <(list_wifi)

    local s w
    for s in "${usb[@]}"; do
        if w=$(promote_usb "$s"); then
            targets+=("$w")
        else
            warn "$s: no wlan ip, using usb"
            targets+=("$s")
        fi
    done

    # merge already-wifi devices + any fresh ones from promotion
    mapfile -t wifi < <(list_wifi)
    targets+=("${wifi[@]}")

    if [[ ${#targets[@]} -eq 0 ]]; then
        local gw
        gw=$(gateway_probe) && targets+=("$gw")
    fi

    # dedupe
    declare -A seen=(); local d deduped=()
    for d in "${targets[@]}"; do
        [[ -n "${seen[$d]:-}" ]] && continue
        seen[$d]=1; deduped+=("$d")
    done
    printf '%s\n' "${deduped[@]}"
}

# ── launch ─────────────────────────────────────────────────────────────
extra_flags() {
    local extra=()
    "$SCRCPY" --help 2>&1 | grep -q -- '--no-audio' && extra+=(--no-audio)
    printf '%s\n' "${extra[@]}"
}

launch_all() {
    local pids=() i=0 dev
    mapfile -t extra < <(extra_flags)

    for dev in "$@"; do
        i=$((i+1))
        log "spawn [$i] $dev"
        "$SCRCPY" -s "$dev" \
            --window-title "phone-$i · $dev" \
            --max-size="${SCRCPY_MAX_SIZE:-1280}" \
            --video-bit-rate="${SCRCPY_BITRATE:-4M}" \
            "${extra[@]}" \
            >/dev/null 2>&1 &
        pids+=("$!")
    done

    ok "${#pids[@]} session(s) live — ctrl-c to terminate all"
    trap 'kill "${pids[@]}" 2>/dev/null || true; wait 2>/dev/null || true; exit 0' INT TERM
    wait
}

# ── main ───────────────────────────────────────────────────────────────
main() {
    case "${1:-}" in
        -h|--help)    usage; exit 0 ;;
        -v|--version) printf '%s %s\n' "$SELF" "$VERSION"; exit 0 ;;
        --stop)       pkill -f 'scrcpy.*-s' && ok "killed" || warn "nothing to kill"; exit 0 ;;
        --list)
            adb start-server >/dev/null 2>&1 || true
            printf '%s── usb ──%s\n' "$DIM" "$R";  list_usb
            printf '%s── wifi ──%s\n' "$DIM" "$R"; list_wifi
            exit 0
            ;;
        "") : ;;
        *)  die "unknown flag: $1 (try --help)" ;;
    esac

    banner
    printf '  %sv%s%s\n\n' "$DIM" "$VERSION" "$R"

    log "checking dependencies"
    need adb
    if [[ ! -f /etc/udev/rules.d/51-android.rules ]] && command -v apt-get &>/dev/null; then
        sudo apt-get install -y android-sdk-platform-tools-common >/dev/null 2>&1 || true
    fi
    ensure_scrcpy

    adb start-server >/dev/null 2>&1 || true

    log "scanning devices"
    mapfile -t targets < <(collect_targets)

    [[ ${#targets[@]} -eq 0 ]] && die "no devices found — plug in via usb or join phone's hotspot"

    ok "targets (${#targets[@]}):"
    local i=0 t
    for t in "${targets[@]}"; do
        i=$((i+1)); printf '    %s[%d]%s %s\n' "$DIM" "$i" "$R" "$t"
    done

    launch_all "${targets[@]}"
}

main "$@"
