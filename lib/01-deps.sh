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
    command -v curl &>/dev/null || pkg_install curl
    
    local arch url tmp d api_url
    arch=$(uname -m)
    api_url="https://api.github.com/repos/Genymobile/scrcpy/releases/latest"
    
    if [[ "$arch" == "x86_64" ]]; then
        url=$(curl -s "$api_url" | grep "browser_download_url.*linux-x86_64.tar.gz" | cut -d '"' -f 4)
    elif [[ "$arch" == "aarch64" ]]; then
        url=$(curl -s "$api_url" | grep "browser_download_url.*linux-aarch64.tar.gz" | cut -d '"' -f 4)
    else
        die "unsupported arch: $arch" $EXIT_ERR_DEP
    fi

    [[ -z "$url" ]] && die "failed to find download URL for latest scrcpy" $EXIT_ERR_DEP
    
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

do_purge_deps() {
    warn "This will remove scrcpy, adb, xclip, wmctrl, libnotify-bin, and curl."
    read -rp "Are you sure? [y/N] " ans
    [[ "$ans" =~ ^[Yy]$ ]] || return 0
    
    local pkgs=("scrcpy" "adb" "xclip" "wmctrl" "libnotify-bin" "curl")
    local pm_cmd=""
    
    if command -v apt-get &>/dev/null; then
        pm_cmd="sudo apt-get remove --purge -y"
    elif command -v dnf &>/dev/null; then
        pm_cmd="sudo dnf remove -y"
    elif command -v pacman &>/dev/null; then
        pm_cmd="sudo pacman -Rns --noconfirm"
    else
        die "unsupported package manager" $EXIT_ERR_DEP
    fi
    
    for p in "${pkgs[@]}"; do
        log "removing $p..."
        $pm_cmd "$p" &>/dev/null || warn "failed to remove $p"
    done
    ok "dependencies purged (run scrcpy-multi to auto-install them again)"
}
