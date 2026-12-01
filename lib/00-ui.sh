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
    █  mirror driver                v3.2.0 █
    ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
BANNER
    printf '%s\n\n' "$R"
}

show_controls() {
    printf '\n%s─── controls ───%s\n' "$DIM" "$R"
    printf '  %sscrcpy-multi --stop%s         kill all\n' "$CYN" "$R"
    printf '  %sscrcpy-multi --status%s       device stats\n' "$CYN" "$R"
    printf '  %sscrcpy-multi --tui%s          interactive menu\n' "$CYN" "$R"
    printf '%s─────────────────%s\n\n' "$DIM" "$R"
}

usage() {
    cat <<USAGE
${B}usage${R}: $SELF [flags]

  (none)                launches interactive TUI menu (if no args)
  --profile <name>      load settings from config.ini
  --turbo               max quality (high bitrate, 60fps, 1080p)
  --auto-bitrate        check ping and drop quality if Wi-Fi is slow
  --no-auto-bitrate     disable auto-bitrate
  --audio               enable audio forwarding
  --keyboard <mode>     keyboard mode (sdk, uhid, disabled)
  --hwdec <mode>        hardware decode (auto, vaapi, disabled)
  --grid                auto-tile windows
  --record <path>       record screen to MP4
  --only <pattern>      filter devices

${B}utilities${R}:
  --monitor             live terminal dashboard (like htop, ctrl-c to exit)
  --status              show one-time battery, temperature, ping, and model
  --tui                 launch interactive menu
  --clean               delete old logs and temp files
  --push-file <file>    push file to /sdcard/Download/ on all devices
  --pull-file <path>    pull file/folder to ./downloads/
  --paste-text          push text from PC clipboard to phone
  --paste-clip          push image from PC clipboard to phone
  --screenshot <dir>    take screenshot from all devices
  --install-apk <path>  install APK on all devices

${B}system${R}:
  --list                list detected devices
  --doctor              run environment diagnostics
  --stop                kill all sessions
  --forget              clear local ADB keys
  --purge-deps          uninstall scrcpy, adb, xclip, etc.
  --install             symlink self into ~/.local/bin
  --help, --version     self-explanatory
USAGE
}
