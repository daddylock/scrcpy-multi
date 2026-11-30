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
    cat <<'BANNER'
    ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
    █  scrcpy-multi  ·  wireless android  █
    █  mirror driver                v3.1.0 █
    ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
BANNER
    printf '%s\n\n' "$R"
}

show_controls() {
    printf '\n%s─── controls ───%s\n' "$DIM" "$R"
    printf '  another terminal:\n'
    printf '    %sscrcpy-multi --stop%s         kill all sessions\n'            "$CYN" "$R"
    printf '    %sscrcpy-multi --logs [N]%s     tail logs\n'                    "$CYN" "$R"
    printf '    %sscrcpy-multi --list%s         list detected devices\n'         "$CYN" "$R"
    printf '    %sscrcpy-multi --watch%s        auto-launch on plug-in\n'        "$CYN" "$R"
    printf '    %sscrcpy-multi --doctor%s       check environment health\n'      "$CYN" "$R"
    printf '\n  inside scrcpy window:\n'
    printf '    MOD is Alt (or Super). Change with: SCRCPY_SHORTCUT_MOD=lctrl\n'
    printf '    Alt+H Home | Alt+B Back | Alt+Q Close | Ctrl+Shift+V Paste\n'
    printf '%s─────────────────%s\n\n' "$DIM" "$R"
}

usage() {
    cat <<USAGE
${B}usage${R}: $SELF [flags]

  (none)                scan devices, promote USB → Wi-Fi, launch
  --profile <name>      load settings from config.ini (default: default)
  --audio               enable audio forwarding (default: off)
  --no-audio            disable audio forwarding
  --audio-source <src>  output (default) | mic | playback
  --keyboard <mode>     keyboard mode (sdk, uhid, disabled) - use uhid for cyrillic
  --hwdec <mode>        hardware decode (auto, vaapi, disabled)
  --fps                 print actual FPS to the session log
  --grid                auto-tile windows (needs wmctrl)
  --reconnect           auto-reconnect dead sessions
  --notify              desktop notification on connect (needs notify-send)
  --record <path>       record screen to MP4 (supports %d for device index)
  --only <pattern>      run ONLY matching devices (serial or model)
  --exclude <pattern>   EXCLUDE matching devices (serial or model)
  --per-device <serial>=<args>  custom scrcpy args for a specific device

${B}utilities${R}:
  --paste-clip          push image from PC clipboard to /sdcard/Download/ on all devices
  --screenshot <dir>    take screenshot from all devices
  --push <local> <remote>   push file to all devices
  --pull <remote> <local>   pull file from all devices
  --install-apk <path>  install APK on all devices
  --list                list detected devices as a table
  --doctor              run environment diagnostics
  --purge-deps          uninstall scrcpy, adb, xclip, etc. (for testing auto-install)
  --pair / --pair-qr    wireless pairing (Android 11+)
  --connect <IP:PORT>   connect to wireless-debugging address
  --watch [N]           watch mode: auto-launch when new device appears
  --logs [N]            tail logs (all, or specific session N)
  --stop                kill all running scrcpy sessions
  --forget              clear local ADB keys & stop server
  --install             symlink self into ~/.local/bin
  --help, --version     self-explanatory

${B}env${R}:
  SCRCPY_BIN, SCRCPY_MAX_SIZE, SCRCPY_BITRATE, SCRCPY_SHORTCUT_MOD
  SCRCPY_AUDIO (0|1), SCRCPY_AUDIO_SOURCE (output|mic|playback)
  SCRCPY_MAX_FPS, SCRCPY_CODEC (h264|h265|av1)
  SCRCPY_RECONNECT (0|1), SCRCPY_GRID (0|1), SCRCPY_NOTIFY (0|1)
USAGE
}
