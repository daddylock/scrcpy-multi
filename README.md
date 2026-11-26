# scrcpy-multi

> wireless android mirror driver — plug, promote, play.

![shell](https://img.shields.io/badge/shell-bash-4EAA25?logo=gnu-bash&logoColor=white)
![platform](https://img.shields.io/badge/platform-linux-lightgrey)
![license](https://img.shields.io/badge/license-MIT-blue)

`scrcpy-multi` is a thin wrapper around [scrcpy] + adb that removes the boring part:

1. auto-detects **every** Android device (USB or already on Wi-Fi),
2. promotes USB devices to `adb tcpip` over Wi-Fi automatically,
3. spawns one independent scrcpy window per device,
4. handles the "hotspot IP keeps changing" pain without asking you for IPs.

No apps on the phone. No root. No telemetry. Just shell.

[scrcpy]: https://github.com/Genymobile/scrcpy

---

## features

- **zero-config** — if you're on the same Wi-Fi as the phone (or your own hotspot), it just works
- **multi-device** — two phones? three? run `scrcpy-multi` and get one window each
- **auto Wi-Fi promotion** — USB in, Wi-Fi out, cable unplugged in the same command
- **dependency auto-install** — `adb`, `scrcpy`, udev rules: no, they don't need manual setup
- **idempotent target list** — deduped, sorted, printed with serials so you know which is which
- **kill-switch** — `--stop` nukes every session without `ps aux | grep`

## requirements

- Linux (tested: Linux Mint 22 / Ubuntu 24.04)
- `adb` on `PATH`
- `scrcpy >= 1.22` on `PATH` or as a local `./scrcpy-linux-*/scrcpy` binary
  - static build from [releases](https://github.com/Genymobile/scrcpy/releases) recommended
- Android device with **USB debugging** enabled (Settings → About phone → tap *Build number* x7 → Developer options → USB debugging)

## install

```bash
git clone https://github.com/daddylock/scrcpy-multi.git
cd scrcpy-multi
chmod +x scrcpy-multi.sh
ln -sf "$PWD/scrcpy-multi.sh" ~/.local/bin/scrcpy-multi
```

Make sure `~/.local/bin` is on `$PATH`.

## usage

```bash
# single device, plugged via USB — promotes to Wi-Fi automatically
./scrcpy-multi.sh

# only list what adb currently sees
./scrcpy-multi.sh --list

# kill every live session
./scrcpy-multi.sh --stop

# dial down quality for slow Wi-Fi
SCRCPY_MAX_SIZE=1024 SCRCPY_BITRATE=2M ./scrcpy-multi.sh

# point at a specific scrcpy build
SCRCPY_BIN=~/scrcpy-linux-x86_64-v5.0.1/scrcpy ./scrcpy-multi.sh
```

### multi-device

Plug in `N` phones (or have them already `adb connect`-ed on the same Wi-Fi),
run once, get `N` windows. Each window title is `phone-<n> · <serial>` so you can
tell them apart.

## how it works

1. `adb start-server`
2. for each **USB** serial:
   - read `ip route` inside the device → grab `wlan0` source IP
   - `adb tcpip 5555`
   - `adb connect <ip>:5555`
3. fall back to `ip route` **gateway** on the host if no devices are visible
   (this is what makes hotspot mode work — the phone *is* the gateway)
4. `scrcpy -s <serial>` in parallel, one process per target

## troubleshooting

| symptom | fix |
|---|---|
| `insufficient permissions for device` | `sudo usermod -aG plugdev $USER`, then re-login |
| `device unauthorized` | unlock phone, tap *Allow* in the USB debugging prompt |
| `Connection refused` on `<ip>:5555` | phone and PC are on different subnets — join the phone's hotspot |
| `scrcpy: unrecognized option '--no-audio'` | apt scrcpy is 1.25; download static build from releases |
| window opens but no video | another app on the phone is holding the screen — close games/camera |

## license

MIT — see [LICENSE](LICENSE).

---

built by [@daddylock](https://github.com/daddylock)
