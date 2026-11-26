# scrcpy-multi

> wireless android mirror driver — plug, promote, play

**🇬🇧 [English](#english) · 🇷🇺 [Русский](#русский)**

---

## English

`scrcpy-multi` is a thin bash wrapper around [scrcpy][scrcpy] + adb that removes the boring parts:

1. auto-detects **every** Android device (USB or already on Wi-Fi)
2. promotes USB devices to `adb tcpip` over Wi-Fi automatically
3. spawns **one independent scrcpy window per device**
4. survives the "hotspot IP keeps changing" pain — no manual IPs ever

No apps on the phone. No root. No telemetry. Just shell.

### Features

- **zero-config** — on same Wi-Fi as the phone (or its hotspot), it just works
- **multi-device** — two phones? three? one window each
- **auto Wi-Fi promotion** — USB in, Wi-Fi out, cable unplugged in one command
- **dependency auto-install** — `adb`, `scrcpy`, udev rules: no manual setup
- **per-session logs** — `/tmp/scrcpy-multi-N.log`, and if a session dies — you see why
- **kill-switch** — `--stop` nukes every session, no `ps aux | grep`
- **self-install** — `--install` symlinks into `~/.local/bin`

### Requirements

- Linux (tested: Linux Mint 22 / Ubuntu 24.04)
- `adb` on `PATH`
- `scrcpy >= 1.22` on `PATH` (or the script will auto-download a static build)
- Android device with **USB debugging** enabled
  (Settings → About phone → tap *Build number* x7 → Developer options → USB debugging)

### Install

```bash
git clone https://github.com/daddylock/scrcpy-multi.git
cd scrcpy-multi
chmod +x scrcpy-multi.sh
./scrcpy-multi.sh --install    # → ~/.local/bin/scrcpy-multi
# если ~/.local/bin не в PATH — скрипт сам допишет в ~/.bashrc
source ~/.bashrc
```

### Usage

```bash
scrcpy-multi                    # auto-scan, promote, launch
scrcpy-multi --list             # show what adb currently sees
scrcpy-multi --stop             # kill every session
scrcpy-multi --install          # symlink into ~/.local/bin
SCRCPY_MAX_SIZE=1024 SCRCPY_BITRATE=2M scrcpy-multi   # слабый Wi-Fi
SCRCPY_BIN=/path/to/scrcpy scrcpy-multi                # конкретный бинарник
```

### Hotkeys (inside scrcpy window)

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

### Troubleshooting

| Symptom | Fix |
|---|---|
| `insufficient permissions for device` | `sudo usermod -aG plugdev $USER`, then re-login |
| `device unauthorized` | unlock phone, tap *Allow* on USB-debug prompt |
| `Connection refused` on `:5555` | PC and phone on different subnets — join phone's hotspot |
| `scrcpy: unrecognized option '--no-audio'` | apt scrcpy is 1.25; download static build manually |
| Window opens but black | close games/camera on phone, they grab the screen |
| `session died` at launch | check `/tmp/scrcpy-multi-N.log` |

### How it works

1. `adb start-server`
2. for each **USB** serial → read `ip route` inside device → grab `wlan0` source IP
3. `adb tcpip 5555` → `adb connect <ip>:5555`
4. fallback to host `ip route` **gateway** if no devices seen (hotspot case)
5. `scrcpy -s <serial>` in parallel, one process per target, one log per target

### License

MIT — see [LICENSE](LICENSE).

Built by [@daddylock](https://github.com/daddylock)

[scrcpy]: https://github.com/Genymobile/scrcpy

---

## Русский

`scrcpy-multi` — тонкая bash-обёртка над [scrcpy][scrcpy] и adb, которая убирает всю скучную часть:

1. автоопределяет **все** Android-устройства (USB или уже по Wi-Fi)
2. автоматически переводит USB-устройства в `adb tcpip` по Wi-Fi
3. запускает **отдельное окно scrcpy на каждое устройство**
4. переживает «IP хотспота меняется» — никаких ручных адресов

Никаких приложений на телефоне. Без root. Без телеметрии. Просто шелл.

### Фишки

- **zero-config** — если ты в одной Wi-Fi с телефоном (или в его хотспоте) — работает из коробки
- **мультидевайс** — два телефона? три? — по окну на каждый
- **авто Wi-Fi** — вставил USB, вынул USB, уже по воздуху, одной командой
- **автоустановка зависимостей** — `adb`, `scrcpy`, udev-правила: руками ничего
- **лог на сессию** — `/tmp/scrcpy-multi-N.log`, если сессия умерла — увидишь почему
- **kill-switch** — `--stop` убивает все сессии, без `ps aux | grep`
- **self-install** — `--install` делает симлинк в `~/.local/bin`

### Требования

- Linux (проверено: Linux Mint 22 / Ubuntu 24.04)
- `adb` в `PATH`
- `scrcpy >= 1.22` в `PATH` (или скрипт сам скачает статическую сборку)
- Android с включённой **отладкой по USB**
  (Настройки → О телефоне → тап по *Номер сборки* x7 → Для разработчиков → Отладка по USB)

### Установка

```bash
git clone https://github.com/daddylock/scrcpy-multi.git
cd scrcpy-multi
chmod +x scrcpy-multi.sh
./scrcpy-multi.sh --install    # → ~/.local/bin/scrcpy-multi
# если ~/.local/bin не в PATH — скрипт сам допишет в ~/.bashrc
source ~/.bashrc
```

### Использование

```bash
scrcpy-multi                    # автоскан, промоушен, запуск
scrcpy-multi --list             # что сейчас видит adb
scrcpy-multi --stop             # убить все сессии
scrcpy-multi --install          # симлинк в ~/.local/bin
SCRCPY_MAX_SIZE=1024 SCRCPY_BITRATE=2M scrcpy-multi   # слабый Wi-Fi
SCRCPY_BIN=/путь/к/scrcpy scrcpy-multi                # конкретный бинарник
```

### Горячие клавиши (в окне scrcpy)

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

### Если что-то не так

| Симптом | Что делать |
|---|---|
| `insufficient permissions for device` | `sudo usermod -aG plugdev $USER`, перезайти |
| `device unauthorized` | разблокируй телефон, нажми *Разрешить* |
| `Connection refused` на `:5555` | ПК и телефон в разных подсетях — подключись к хотспоту телефона |
| `scrcpy: unrecognized option '--no-audio'` | apt-версия 1.25 старая, скачай статическую сборку |
| Окно есть, но чёрное | закрой игры/камеру на телефоне, они держат экран |
| `session died` при запуске | смотри `/tmp/scrcpy-multi-N.log` |

### Как это работает

1. `adb start-server`
2. для каждого **USB**-сериала → `ip route` внутри устройства → берём IP с `wlan0`
3. `adb tcpip 5555` → `adb connect <ip>:5555`
4. fallback: если устройств не видно — пробуем шлюз хоста (кейс хотспота)
5. `scrcpy -s <serial>` параллельно, по процессу и логу на каждый target

### Лицензия

MIT — см. [LICENSE](LICENSE).

Сделал [@daddylock](https://github.com/daddylock)

[scrcpy]: https://github.com/Genymobile/scrcpy
