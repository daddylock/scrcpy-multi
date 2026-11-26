# scrcpy-multi

> wireless android mirror driver — plug, promote, play

**🇬🇧 [English](#english) · 🇷🇺 [Русский](#русский)**

![shell](https://img.shields.io/badge/shell-bash%20%7C%20powershell-4EAA25)
![platform](https://img.shields.io/badge/platform-linux%20%7C%20windows-lightgrey)
![license](https://img.shields.io/badge/license-MIT-blue)
![version](https://img.shields.io/badge/version-2.0.0-blue)

> ⚠️ **Tested on:** Linux Mint 22 (Ubuntu 24.04 base, `apt`). Windows script is written against
> PowerShell 5.1 + `winget` on Win10/11 but **has not yet been battle-tested** — treat as beta.
> Other package managers (`dnf`, `pacman`, `zypper`, `choco`) are wired in but not verified; will be
> polished in later releases.
>
> ⚠️ **Проверено на:** Linux Mint 22 (Ubuntu 24.04, `apt`). Windows-скрипт написан под PowerShell 5.1 +
> `winget` на Win10/11, но **ещё не обкатан в бою** — считай бетой. Остальные пакетные менеджеры
> (`dnf`, `pacman`, `zypper`, `choco`) вписаны, но не проверены — доделаем в следующих релизах.

---

## English

`scrcpy-multi` is a thin wrapper around [scrcpy][scrcpy] + adb that removes the boring parts:

1. auto-detects **every** Android device (USB or already on Wi-Fi)
2. promotes USB devices to `adb tcpip` over Wi-Fi automatically
3. spawns **one independent scrcpy window per device**
4. survives the "hotspot IP keeps changing" pain — no manual IPs ever

No apps on the phone. No root. No telemetry. Just shell.

### Platform support

| Platform | Script              | Deps install                | Status         |
|----------|---------------------|-----------------------------|----------------|
| Linux    | `scrcpy-multi.sh`   | apt · dnf · pacman · zypper | ✅ tested      |
| Windows  | `scrcpy-multi.ps1`  | winget                      | 🧪 beta        |

### Features

- **zero-config** — on same Wi-Fi as the phone (or its hotspot), it just works
- **multi-device** — two phones? three? one window each
- **auto Wi-Fi promotion** — USB in, Wi-Fi out, cable unplugged in one command
- **dependency auto-install** — `adb`, `scrcpy`: no manual setup
- **version-aware flags** — works with scrcpy 1.22+ and 2.x+ (auto-picks `--bit-rate` vs `--video-bit-rate`)
- **per-session logs** — if a session dies, you see the tail right in the terminal
- **kill-switch** — `--stop` nukes every session, no `ps aux | grep`
- **self-install** — `--install` puts the command on your PATH

### Install

#### Linux

```bash
git clone https://github.com/daddylock/scrcpy-multi.git
cd scrcpy-multi
chmod +x scrcpy-multi.sh
./scrcpy-multi.sh --install    # → ~/.local/bin/scrcpy-multi
source ~/.bashrc
```

#### Windows

```powershell
git clone https://github.com/daddylock/scrcpy-multi.git
cd scrcpy-multi
.\scrcpy-multi.ps1 -Install     # → %LOCALAPPDATA%\scrcpy-multi + User PATH
# reopen terminal
```

If PowerShell blocks the script:

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

### Usage

#### Linux

```bash
scrcpy-multi                                 # auto-scan, promote, launch
scrcpy-multi --list                          # what adb currently sees
scrcpy-multi --stop                          # kill every session
scrcpy-multi --install                       # symlink into ~/.local/bin
SCRCPY_MAX_SIZE=1024 SCRCPY_BITRATE=2M scrcpy-multi   # weak Wi-Fi
SCRCPY_BIN=/path/to/scrcpy scrcpy-multi                # specific binary
```

#### Windows

```powershell
scrcpy-multi                                 # auto-scan, promote, launch
scrcpy-multi -List                           # what adb currently sees
scrcpy-multi -Stop                           # kill every session
scrcpy-multi -Install                        # install to LOCALAPPDATA
$env:SCRCPY_MAX_SIZE=1024; $env:SCRCPY_BITRATE='2M'; scrcpy-multi
$env:SCRCPY_BIN='C:\tools\scrcpy.exe'; scrcpy-multi
```

### Hotkeys (inside scrcpy window — same on both platforms)

| Keys | Action |
|---|---|
| `Ctrl+H` | Home |
| `Ctrl+B` | Back |
| `Ctrl+S` | Recent apps |
| `Ctrl+P` | Toggle phone screen |
| `Ctrl+O` | Phone screen off, keep mirror |
| `Ctrl+Shift+V` | Paste PC clipboard into phone |
| `Ctrl+R` | Rotate |
| `Alt+F` | Fullscreen |
| `Ctrl+Q` | Close |

### How it works

1. `adb start-server`
2. for each **USB** serial → read `ip route` inside device → grab `wlan0` source IP
3. `adb tcpip 5555` → `adb connect <ip>:5555`
4. fallback to host **default gateway** if no devices seen (hotspot case — phone *is* the gateway)
5. `scrcpy -s <serial>` in parallel, one process per target, one log per target

### Troubleshooting

| Symptom | Fix |
|---|---|
| `insufficient permissions for device` (Linux) | `sudo usermod -aG plugdev $USER`, then re-login |
| `device unauthorized` | unlock phone, tap *Allow* on USB-debug prompt |
| `Connection refused` on `:5555` | PC and phone on different subnets — join phone's hotspot |
| `scrcpy: unrecognized option` | old apt/package version; static build is preferred |
| Window opens but black | close games/camera on phone, they grab the screen |
| `session died` at launch | check the log path printed above |

### License

MIT — see [LICENSE](LICENSE).

Built by [@daddylock](https://github.com/daddylock)

[scrcpy]: https://github.com/Genymobile/scrcpy

---

## Русский

`scrcpy-multi` — тонкая обёртка над [scrcpy][scrcpy] и adb, которая убирает всю скучную часть:

1. автоопределяет **все** Android-устройства (USB или уже по Wi-Fi)
2. автоматически переводит USB-устройства в `adb tcpip` по Wi-Fi
3. запускает **отдельное окно scrcpy на каждое устройство**
4. переживает «IP хотспота меняется» — никаких ручных адресов

Никаких приложений на телефоне. Без root. Без телеметрии. Просто шелл.

### Поддержка платформ

| Платформа | Скрипт              | Установка зависимостей       | Статус          |
|-----------|---------------------|------------------------------|-----------------|
| Linux     | `scrcpy-multi.sh`   | apt · dnf · pacman · zypper  | ✅ проверено    |
| Windows   | `scrcpy-multi.ps1`  | winget                       | 🧪 бета         |

### Фишки

- **zero-config** — если ты в одной Wi-Fi с телефоном (или в его хотспоте) — работает из коробки
- **мультидевайс** — два телефона? три? — по окну на каждый
- **авто Wi-Fi** — вставил USB, вынул USB, уже по воздуху, одной командой
- **автоустановка зависимостей** — `adb`, `scrcpy`: руками ничего
- **флаги под версию** — работает со scrcpy 1.22+ и 2.x+ (сам выбирает `--bit-rate` или `--video-bit-rate`)
- **лог на сессию** — если сессия умерла, tail показывается сразу в терминале
- **kill-switch** — `--stop` / `-Stop` убивает все сессии, без `ps aux | grep`
- **self-install** — `--install` / `-Install` кладёт команду в PATH

### Установка

#### Linux

```bash
git clone https://github.com/daddylock/scrcpy-multi.git
cd scrcpy-multi
chmod +x scrcpy-multi.sh
./scrcpy-multi.sh --install    # → ~/.local/bin/scrcpy-multi
source ~/.bashrc
```

#### Windows

```powershell
git clone https://github.com/daddylock/scrcpy-multi.git
cd scrcpy-multi
.\scrcpy-multi.ps1 -Install     # → %LOCALAPPDATA%\scrcpy-multi + User PATH
# перезапусти терминал
```

Если PowerShell блокирует скрипт:

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

### Использование

#### Linux

```bash
scrcpy-multi                                 # автоскан, промоушен, запуск
scrcpy-multi --list                          # что сейчас видит adb
scrcpy-multi --stop                          # убить все сессии
scrcpy-multi --install                       # симлинк в ~/.local/bin
SCRCPY_MAX_SIZE=1024 SCRCPY_BITRATE=2M scrcpy-multi   # слабый Wi-Fi
SCRCPY_BIN=/путь/к/scrcpy scrcpy-multi                 # конкретный бинарник
```

#### Windows

```powershell
scrcpy-multi                                 # автоскан, промоушен, запуск
scrcpy-multi -List                           # что сейчас видит adb
scrcpy-multi -Stop                           # убить все сессии
scrcpy-multi -Install                        # поставить в LOCALAPPDATA
$env:SCRCPY_MAX_SIZE=1024; $env:SCRCPY_BITRATE='2M'; scrcpy-multi
$env:SCRCPY_BIN='C:\tools\scrcpy.exe'; scrcpy-multi
```

### Горячие клавиши (в окне scrcpy — одинаково на обеих ОС)

| Клавиши | Действие |
|---|---|
| `Ctrl+H` | Домой |
| `Ctrl+B` | Назад |
| `Ctrl+S` | Недавние приложения |
| `Ctrl+P` | Вкл/выкл экран телефона |
| `Ctrl+O` | Погасить экран телефона, оставить трансляцию |
| `Ctrl+Shift+V` | Вставить буфер обмена с ПК в телефон |
| `Ctrl+R` | Повернуть |
| `Alt+F` | Во весь экран |
| `Ctrl+Q` | Закрыть |

### Как это работает

1. `adb start-server`
2. для каждого **USB**-сериала → `ip route` внутри устройства → берём IP с `wlan0`
3. `adb tcpip 5555` → `adb connect <ip>:5555`
4. fallback: если устройств не видно — пробуем шлюз хоста (кейс хотспота — телефон *это* шлюз)
5. `scrcpy -s <serial>` параллельно, по процессу и логу на каждый target

### Если что-то не так

| Симптом | Что делать |
|---|---|
| `insufficient permissions for device` (Linux) | `sudo usermod -aG plugdev $USER`, перезайти |
| `device unauthorized` | разблокируй телефон, нажми *Разрешить* |
| `Connection refused` на `:5555` | ПК и телефон в разных подсетях — подключись к хотспоту телефона |
| `scrcpy: unrecognized option` | старая версия из пакета; предпочтительнее статическая сборка |
| Окно есть, но чёрное | закрой игры/камеру на телефоне, они держат экран |
| `session died` при запуске | смотри путь к логу, который вывелся выше |

### Лицензия

MIT — см. [LICENSE](LICENSE).

Сделал [@daddylock](https://github.com/daddylock)

[scrcpy]: https://github.com/Genymobile/scrcpy
