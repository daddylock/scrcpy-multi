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
    █  mirror driver                v2.5.0 █
    ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
BANNER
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
    cat <<USAGE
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
  --scrcpy-args="..."   pass custom args to scrcpy (e.g. "--turn-screen-off")

${B}env${R}:
  SCRCPY_BIN, SCRCPY_MAX_SIZE, SCRCPY_BITRATE, SCRCPY_SHORTCUT_MOD
  SCRCPY_AUDIO (0|1), SCRCPY_AUDIO_SOURCE (output|mic|playback)
  SCRCPY_MAX_FPS (default: unlimited), SCRCPY_CODEC (h264|h265|av1)

${B}requirements${R}:
  adb (android-tools), scrcpy >=1.22, curl, bash >=4.2
  Audio requires Android 11+ (API 30+); on Android 11 the screen must be unlocked.
USAGE
}
