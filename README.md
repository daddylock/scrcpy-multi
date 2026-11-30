# scrcpy-multi

> wireless android mirror driver — plug, promote, play

[![Lint](https://github.com/daddylock/scrcpy-multi/actions/workflows/lint.yml/badge.svg)](https://github.com/daddylock/scrcpy-multi/actions/workflows/lint.yml)
[![Tag](https://img.shields.io/github/v/tag/daddylock/scrcpy-multi?style=flat-square)](https://github.com/daddylock/scrcpy-multi/tags)
[![License](https://img.shields.io/github/license/daddylock/scrcpy-multi?style=flat-square)](https://github.com/daddylock/scrcpy-multi/blob/main/LICENSE)
![Platform](https://img.shields.io/badge/platform-linux-blue?style=flat-square)

**🇬🇧 [English](#english) · 🇷🇺 [Русский](#русский)**

---

## English

`scrcpy-multi` is a thin wrapper around [scrcpy][scrcpy] + adb that removes the boring parts:

1. auto-detects **every** Android device (USB or already on Wi-Fi)
2. promotes USB devices to `adb tcpip` over Wi-Fi automatically
3. spawns **one independent scrcpy window per device**
4. survives the "hotspot IP keeps changing" pain — no manual IPs ever

No apps on the phone. No root. No telemetry. Just shell.

### Platform support

| Platform | Script              | Deps install                | Status      |
|----------|---------------------|-----------------------------|-------------|
| Linux    | `scrcpy-multi.sh`   | apt · dnf · pacman · zypper | ✅ tested   |

### Features

- **zero-config** — on same Wi-Fi as the phone (or its hotspot), it just works
- **multi-device** — two phones? three? one window each
- **auto Wi-Fi promotion** — USB in, Wi-Fi out, cable unplugged in one command
- **audio forwarding** — `--audio` sends sound to PC (Android 11+)
- **FPS control** — `SCRCPY_MAX_FPS=60` to cap frame rate
- **codec selection** — `SCRCPY_CODEC=h265` for better quality at same bitrate
- **watch mode** — `--watch` auto-launches a window whenever a device appears
- **QR pairing** — `--pair-qr` pairs via QR code (Android 11+)
- **log tailing** — `--logs [N]` follows session logs live
- **doctor** — `--doctor` checks adb, scrcpy, udev and device health
- **filtering** — `--only <pat>` / `--exclude <pat>` to run only specific devices
- **per-device args** — `--per-device <serial>=<args>` for custom scrcpy flags per device
- **custom args** — `--scrcpy-args="--turn-screen-off"` to pass anything to scrcpy

### Architecture

To keep the codebase maintainable, `scrcpy-multi` is heavily modularized. The main script is just a tiny entrypoint:

- `scrcpy-multi.sh` — main entry point & `lib` loader
- `lib/00-ui.sh` — colors, logs, banner, help text
- `lib/01-deps.sh` — dependency checks (adb, scrcpy) & auto-install
- `lib/02-devices.sh` — ADB logic (USB promotion, gateway probe, target collection)
- `lib/03-flags.sh` — version-aware scrcpy argument builder
- `lib/04-actions.sh` — core commands (doctor, list, launch, watch, pair, etc.)
- `lib/05-main.sh` — CLI argument parsing & routing

### Install

```bash
git clone https://github.com/daddylock/scrcpy-multi.git
cd scrcpy-multi
chmod +x scrcpy-multi.sh
./scrcpy-multi.sh --install    # → ~/.local/bin/scrcpy-multi
source ~/.bashrc
```

### Usage

```bash
scrcpy-multi                        # auto-scan, promote, launch
scrcpy-multi --audio                # with sound
scrcpy-multi --fps                  # print real FPS to log
scrcpy-multi --list                 # what adb currently sees
scrcpy-multi --doctor               # environment check
scrcpy-multi --watch                # auto-launch on plug-in
scrcpy-multi --stop                 # kill every session
scrcpy-multi --install              # symlink into ~/.local/bin
```

### Hotkeys (inside scrcpy window)

**`MOD` is `Alt`, not `Ctrl`.**

| Keys          | Action                          |
|---------------|---------------------------------|
| `Alt+H`       | Home                            |
| `Alt+B`       | Back                            |
| `Alt+S`       | Recent apps                     |
| `Alt+P`       | Toggle phone screen             |
| `Alt+O`       | Phone screen off, keep mirror   |
| `Alt+R`       | Rotate                          |
| `Alt+F`       | Fullscreen                      |
| `Alt+Q`       | Close window                    |
| `Ctrl+Shift+V`| Paste PC clipboard into phone   |

Change modifier: `SCRCPY_SHORTCUT_MOD=lctrl scrcpy-multi`.

### Audio forwarding

Audio works on **Android 11+**. On Android 12+ it just works; on Android 11 you must unlock the screen before launching.

```bash
scrcpy-multi --audio
# or choose source:
scrcpy-multi --audio --audio-source=mic
scrcpy-multi --audio --audio-source=playback
```

### Frame rate & quality

```bash
# Limit max FPS (default: unlimited)
SCRCPY_MAX_FPS=60 scrcpy-multi

# Use H.265 (better quality per bit, slightly more latency)
SCRCPY_CODEC=h265 scrcpy-multi

# Increase bitrate for sharper image
SCRCPY_BITRATE=12M scrcpy-multi

# Print real FPS to log (see /tmp/scrcpy-multi-1.log)
scrcpy-multi --fps
```

### Command templates (quick start)

Copy-paste these snippets to try different features without remembering all flags.

| Scenario | Command |
|----------|---------|
| **Default** (mirror, no audio) | `scrcpy-multi` |
| **With sound** | `scrcpy-multi --audio` |
| **High quality** (H.265, 60fps, 12M) | `SCRCPY_CODEC=h265 SCRCPY_MAX_FPS=60 SCRCPY_BITRATE=12M scrcpy-multi --audio` |
| **Low latency** (weak Wi-Fi) | `SCRCPY_MAX_SIZE=1024 SCRCPY_BITRATE=2M scrcpy-multi` |
| **Only one device** (by serial) | `scrcpy-multi --only 088793725Q001101` |
| **Exclude one device** | `scrcpy-multi --exclude 088793725Q001101` |
| **Custom args** (turn screen off) | `scrcpy-multi --scrcpy-args="--turn-screen-off"` |
| **Per-device audio** | `scrcpy-multi --audio --per-device 088793725Q001101="--audio-source=mic"` |
| **List devices** | `scrcpy-multi --list` |
| **Diagnostics** | `scrcpy-multi --doctor` |
| **Watch mode** | `scrcpy-multi --watch` |
| **QR pairing** | `scrcpy-multi --pair-qr` |

### How it works

1. `adb start-server`
2. for each **USB** serial → read `ip route` inside device → grab `wlan0` source IP
3. `adb tcpip 5555` → `adb connect <ip>:5555`
4. fallback to host **default gateway** if no devices seen (hotspot case)
5. `scrcpy -s <serial>` in parallel, one process per target, one log per target

### Troubleshooting

| Symptom | Fix |
|---|---|
| `insufficient permissions for device` (Linux) | `sudo usermod -aG plugdev $USER`, re-login |
| `device unauthorized` | unlock phone, tap *Allow* |
| `Connection refused` on `:5555` | PC and phone on different subnets |
| `scrcpy: unrecognized option` | old scrcpy; static build is preferred |
| Window opens but black | close games/camera on phone |
| `session died` at launch | check log path printed above |
| **`Alt+H` etc. do nothing** | use `Alt`, not `Ctrl`; ensure window focus |
| **Audio not working** | Android 11+ required; unlock screen on Android 11 |
| **QR pairing hangs** | mDNS blocked (hotspot / client isolation); use USB workflow |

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

### Фишки

- **zero-config** — если ты в одной Wi-Fi с телефоном (или в его хотспоте) — работает из коробки
- **мультидевайс** — два телефона? три? — по окну на каждый
- **авто Wi-Fi** — вставил USB, вынул USB, уже по воздуху, одной командой
- **передача звука** — `--audio` отправляет звук на ПК (Android 11+)
- **контроль FPS** — `SCRCPY_MAX_FPS=60` ограничивает частоту кадров
- **выбор кодека** — `SCRCPY_CODEC=h265` для лучшего качества при том же битрейте
- **watch mode** — `--watch` сам открывает окно, когда появляется устройство
- **QR-спаривание** — `--pair-qr` через QR-код (Android 11+)
- **логи** — `--logs [N]` следит за логом сессии в реальном времени
- **doctor** — `--doctor` проверяет adb, scrcpy, udev и устройства
- **фильтрация** — `--only <pat>` / `--exclude <pat>` для выбора конкретных устройств
- **аргументы для конкретного устройства** — `--per-device <serial>=<args>`
- **кастомные аргументы** — `--scrcpy-args="--turn-screen-off"`

### Архитектура

Чтобы код было легко поддерживать, `scrcpy-multi` разбит на модули. Главный файл — это просто тонкая точка входа:

- `scrcpy-multi.sh` — главная точка входа и загрузчик `lib`
- `lib/00-ui.sh` — цвета, логи, баннер, справка
- `lib/01-deps.sh` — проверка и установка зависимостей
- `lib/02-devices.sh` — логика ADB (promote, gateway probe)
- `lib/03-flags.sh` — сборка аргументов scrcpy под версию
- `lib/04-actions.sh` — doctor, list, launch, watch, pair
- `lib/05-main.sh` — парсер аргументов и роутинг

### Установка

```bash
git clone https://github.com/daddylock/scrcpy-multi.git
cd scrcpy-multi
chmod +x scrcpy-multi.sh
./scrcpy-multi.sh --install    # → ~/.local/bin/scrcpy-multi
source ~/.bashrc
```

### Использование

```bash
scrcpy-multi                        # автоскан, промоушен, запуск
scrcpy-multi --audio                # со звуком
scrcpy-multi --fps                  # выводит реальный FPS в лог
scrcpy-multi --list                 # что сейчас видит adb
scrcpy-multi --doctor               # проверка окружения
scrcpy-multi --watch                # авто-запуск при подключении
scrcpy-multi --stop                 # убить все сессии
scrcpy-multi --install              # симлинк в ~/.local/bin
```

### Горячие клавиши (в окне scrcpy)

**`MOD` — это `Alt`, а не `Ctrl`.**

| Клавиши       | Действие                        |
|---------------|---------------------------------|
| `Alt+H`       | Домой                           |
| `Alt+B`       | Назад                           |
| `Alt+S`       | Недавние приложения             |
| `Alt+P`       | Вкл/выкл экран телефона         |
| `Alt+O`       | Погасить экран, оставить трансляцию |
| `Alt+R`       | Повернуть                       |
| `Alt+F`       | Во весь экран                   |
| `Alt+Q`       | Закрыть окно                    |
| `Ctrl+Shift+V`| Вставить буфер обмена с ПК      |

Сменить модификатор: `SCRCPY_SHORTCUT_MOD=lctrl scrcpy-multi`.

### Передача звука

Звук работает на **Android 11+**. На Android 12+ работает сразу; на Android 11 нужно разблокировать экран перед запуском.

```bash
scrcpy-multi --audio
# или выбрать источник:
scrcpy-multi --audio --audio-source=mic
scrcpy-multi --audio --audio-source=playback
```

### Частота кадров и качество

```bash
# Ограничить максимальный FPS (по умолчанию: без ограничений)
SCRCPY_MAX_FPS=60 scrcpy-multi

# Использовать H.265 (лучше качество, чуть больше задержка)
SCRCPY_CODEC=h265 scrcpy-multi

# Увеличить битрейт для более четкой картинки
SCRCPY_BITRATE=12M scrcpy-multi

# Выводить реальный FPS в лог (см. /tmp/scrcpy-multi-1.log)
scrcpy-multi --fps
```

### Шаблоны команд (быстрый старт)

Копируй и вставляй, чтобы попробовать разные фичи без запоминания всех флагов.

| Сценарий | Команда |
|----------|---------|
| **По умолчанию** (зеркало, без звука) | `scrcpy-multi` |
| **Со звуком** | `scrcpy-multi --audio` |
| **Высокое качество** (H.265, 60fps, 12M) | `SCRCPY_CODEC=h265 SCRCPY_MAX_FPS=60 SCRCPY_BITRATE=12M scrcpy-multi --audio` |
| **Низкая задержка** (слабый Wi-Fi) | `SCRCPY_MAX_SIZE=1024 SCRCPY_BITRATE=2M scrcpy-multi` |
| **Только одно устройство** (по серийнику) | `scrcpy-multi --only 088793725Q001101` |
| **Исключить устройство** | `scrcpy-multi --exclude 088793725Q001101` |
| **Кастомные аргументы** (выключить экран) | `scrcpy-multi --scrcpy-args="--turn-screen-off"` |
| **Звук для конкретного устройства** | `scrcpy-multi --audio --per-device 088793725Q001101="--audio-source=mic"` |
| **Список устройств** | `scrcpy-multi --list` |
| **Диагностика** | `scrcpy-multi --doctor` |
| **Watch mode** | `scrcpy-multi --watch` |
| **QR-спаривание** | `scrcpy-multi --pair-qr` |

### Как это работает

1. `adb start-server`
2. для каждого **USB**-сериала → `ip route` внутри устройства → берём IP с `wlan0`
3. `adb tcpip 5555` → `adb connect <ip>:5555`
4. fallback: если устройств не видно — пробуем шлюз хоста (кейс хотспота)
5. `scrcpy -s <serial>` параллельно, по процессу и логу на каждый target

### Если что-то не так

| Симптом | Что делать |
|---|---|
| `insufficient permissions for device` (Linux) | `sudo usermod -aG plugdev $USER`, перезайти |
| `device unauthorized` | разблокируй телефон, нажми *Разрешить* |
| `Connection refused` на `:5555` | ПК и телефон в разных подсетях |
| `scrcpy: unrecognized option` | старая версия; используй статическую сборку |
| Окно есть, но чёрное | закрой игры/камеру на телефоне |
| `session died` при запуске | смотри путь к логу, который вывелся выше |
| **`Alt+H` и прочие не работают** | используй `Alt`, а не `Ctrl`; убедись, что окно в фокусе |
| **Звук не работает** | нужен Android 11+; на Android 11 разблокируй экран |
| **QR-спаривание висит** | mDNS блокируется; используй USB |

### Лицензия

MIT — см. [LICENSE](LICENSE).

Сделал [@daddylock](https://github.com/daddylock)

[scrcpy]: https://github.com/Genymobile/scrcpy