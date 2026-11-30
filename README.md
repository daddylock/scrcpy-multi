# scrcpy-multi

> wireless android mirror driver — plug, promote, play

[![Lint](https://github.com/daddylock/scrcpy-multi/actions/workflows/lint.yml/badge.svg)](https://github.com/daddylock/scrcpy-multi/actions/workflows/lint.yml)
[![Tag](https://img.shields.io/github/v/tag/daddylock/scrcpy-multi?style=flat-square)](https://github.com/daddylock/scrcpy-multi/tags)
[![License](https://img.shields.io/github/license/daddylock/scrcpy-multi?style=flat-square)](https://github.com/daddylock/scrcpy-multi/blob/main/LICENSE)
![Platform](https://img.shields.io/badge/platform-linux-blue?style=flat-square)

> **Note:** `scrcpy-multi` is an unofficial wrapper around the awesome [scrcpy][scrcpy]. It does not modify the core, but orchestrates multiple instances, handles Wi-Fi promotion, and adds quality-of-life features (profiles, uhid keyboard, file transfer). Use it if you want multi-device support out of the box.

**🇬🇧 [English](#english) · 🇷🇺 [Русский](#русский)**

---

## English

`scrcpy-multi` is a thin wrapper around [scrcpy][scrcpy] + adb that removes the boring parts:

1. auto-detects **every** Android device (USB or already on Wi-Fi)
2. promotes USB devices to `adb tcpip` over Wi-Fi automatically
3. spawns **one independent scrcpy window per device**
4. survives the "hotspot IP keeps changing" pain — no manual IPs ever

No apps on the phone. No root. No telemetry. Just shell.

### Features

- **zero-config** — on same Wi-Fi as the phone (or its hotspot), it just works
- **multi-device** — two phones? three? one window each
- **auto Wi-Fi promotion** — USB in, Wi-Fi out, cable unplugged in one command
- **audio forwarding** — `--audio` sends sound to PC (Android 11+)
- **profiles** — load settings from `config.ini` (`--profile dev`, `--profile recording`)
- **uhid keyboard** — native Cyrillic and special character support out of the box
- **auto-reconnect** — if Wi-Fi drops, the window pops back up automatically
- **file transfer** — push/pull files and install APKs on all devices at once
- **screenshots** — grab the screen from all connected phones simultaneously
- **window grid** — auto-tile multiple windows nicely (needs `wmctrl`)
- **watch mode** — `--watch` auto-launches a window whenever a device appears
- **doctor** — `--doctor` checks adb, scrcpy, udev and device health
- **modular** — no 600-line spaghetti. Every function has its own file in `lib/`.

### Architecture

To keep the codebase maintainable, `scrcpy-multi` is split into modules:

- `scrcpy-multi.sh` — main entry point & `lib` loader
- `lib/00-ui.sh` — colors, logs, banner, help text
- `lib/01-deps.sh` — dependency checks (adb, scrcpy) & auto-install
- `lib/02-devices.sh` — ADB logic (USB promotion, gateway probe)
- `lib/03-flags.sh` — version-aware scrcpy argument builder
- `lib/04-actions.sh` — core commands (doctor, launch, watch, utils)
- `lib/05-main.sh` — CLI argument parsing & routing
- `lib/06-config.sh` — INI config parser for profiles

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
scrcpy-multi --profile dev          # load dev profile from config.ini
scrcpy-multi --audio                # with sound
scrcpy-multi --list                 # what adb currently sees
scrcpy-multi --doctor               # environment check
scrcpy-multi --watch                # auto-launch on plug-in
scrcpy-multi --stop                 # kill every session
```

### Utilities

```bash
scrcpy-multi --screenshot ~/Pictures    # take screenshot from all devices
scrcpy-multi --push ./file.txt /sdcard/ # push file to all devices
scrcpy-multi --pull /sdcard/photo.jpg . # pull file from all devices
scrcpy-multi --install-apk app.apk      # install APK on all devices
scrcpy-multi --record ~/Videos/sess_%d.mp4 # record screen (MP4)
```

### Config & Profiles

Edit `config.ini` in the project root to set up your default flags. Profiles allow you to switch contexts instantly.

```ini
[default]
audio = 0
max_size = 1280
notify = 1

[dev]
audio = 1
logs = 1
reconnect = 1
max_fps = 60
keyboard = uhid
hwdec = disabled

[recording]
audio = 1
max_size = 1920
bitrate = 16M
codec = h265
record = ~/Videos/scrcpy_record_%d.mp4

[badwifi]
audio = 0
max_size = 1024
bitrate = 2M
max_fps = 30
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
| `Alt+K`       | Open hardware keyboard settings |
| `Ctrl+Shift+V`| Paste PC clipboard into phone   |

### Troubleshooting

| Symptom | Fix |
|---|---|
| **Cyrillic doesn't type** | `scrcpy` uses `uhid` by default. Press `Alt+K` in the mirror window to open keyboard settings on Android and add the Russian layout. |
| **`Failed to initialise VAAPI`** | Your GPU doesn't support hardware decoding. Add `hwdec = disabled` to your `config.ini` profile. |
| **Input lag over Wi-Fi** | Connect both PC and phone to a 5GHz network. Try `SCRCPY_MAX_FPS=30` and `SCRCPY_BITRATE=2M`. |
| `device unauthorized` | unlock phone, tap *Allow* on the USB-debug prompt |
| `Connection refused` on `:5555` | PC and phone on different subnets — join phone's hotspot |
| `session died` at launch | check log path printed above (`/tmp/scrcpy-multi-N.log`) |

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

### Фишки

- **zero-config** — если ты в одной Wi-Fi с телефоном (или в его хотспоте) — работает из коробки
- **мультидевайс** — два телефона? три? — по окну на каждый
- **авто Wi-Fi** — вставил USB, вынул USB, уже по воздуху, одной командой
- **передача звука** — `--audio` отправляет звук на ПК (Android 11+)
- **профили** — загрузка настроек из `config.ini` (`--profile dev`, `--profile recording`)
- **uhid клавиатура** — поддержка кириллицы и спецсимволов из коробки
- **авто-реконнект** — если Wi-Fi моргнул, окно само поднимется
- **передача файлов** — push/pull и установка APK на все телефоны разом
- **скриншоты** — снятие экрана со всех подключенных устройств одновременно
- **сетка окон** — авто-тайлинг нескольких окон (нужен `wmctrl`)
- **watch mode** — `--watch` сам открывает окно, когда появляется устройство
- **doctor** — `--doctor` проверяет adb, scrcpy, udev и устройства
- **модульность** — никакой каши из 600 строк. Каждая функция в своём файле в `lib/`.

### Архитектура

Чтобы код было легко поддерживать, `scrcpy-multi` разбит на модули:

- `scrcpy-multi.sh` — главная точка входа и загрузчик `lib`
- `lib/00-ui.sh` — цвета, логи, баннер, справка
- `lib/01-deps.sh` — проверка и установка зависимостей
- `lib/02-devices.sh` — логика ADB (promote, gateway probe)
- `lib/03-flags.sh` — сборка аргументов scrcpy под версию
- `lib/04-actions.sh` — doctor, launch, watch, утилиты
- `lib/05-main.sh` — парсер аргументов и роутинг
- `lib/06-config.sh` — парсер INI-конфигов для профилей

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
scrcpy-multi --profile dev          # загрузить профиль dev из config.ini
scrcpy-multi --audio                # со звуком
scrcpy-multi --list                 # что сейчас видит adb
scrcpy-multi --doctor               # проверка окружения
scrcpy-multi --watch                # авто-запуск при подключении
scrcpy-multi --stop                 # убить все сессии
```

### Утилиты

```bash
scrcpy-multi --screenshot ~/Pictures    # скриншот со всех устройств
scrcpy-multi --push ./file.txt /sdcard/ # закинуть файл на все телефоны
scrcpy-multi --pull /sdcard/photo.jpg . # скачать файл со всех телефонов
scrcpy-multi --install-apk app.apk      # установить APK на все телефоны
scrcpy-multi --record ~/Videos/sess_%d.mp4 # запись экрана в MP4
```

### Конфиг и Профили

Отредактируй `config.ini` в корне проекта, чтобы задать флаги по умолчанию. Профили позволяют мгновенно переключать контекст.

```ini
[default]
audio = 0
max_size = 1280
notify = 1

[dev]
audio = 1
logs = 1
reconnect = 1
max_fps = 60
keyboard = uhid
hwdec = disabled

[recording]
audio = 1
max_size = 1920
bitrate = 16M
codec = h265
record = ~/Videos/scrcpy_record_%d.mp4

[badwifi]
audio = 0
max_size = 1024
bitrate = 2M
max_fps = 30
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
| `Alt+K`       | Открыть настройки клавиатуры на телефоне |
| `Ctrl+Shift+V`| Вставить буфер обмена с ПК      |

### Если что-то не так

| Симптом | Что делать |
|---|---|
| **Кириллица не вводится** | `scrcpy` по умолчанию использует `uhid`. Нажми `Alt+K` в окне трансляции, чтобы открыть настройки физической клавиатуры на Android, и добавь русскую раскладку. |
| **`Failed to initialise VAAPI`** | Твоя видяха не тянет аппаратное декодирование. Добавь `hwdec = disabled` в свой профиль в `config.ini`. |
| **Задержка ввода по Wi-Fi** | Подключи ПК и телефон к сети 5 ГГц. Попробуй `SCRCPY_MAX_FPS=30` и `SCRCPY_BITRATE=2M`. |
| `device unauthorized` | разблокируй телефон, нажми *Разрешить* |
| `Connection refused` на `:5555` | ПК и телефон в разных подсетях — подключись к хотспоту телефона |
| `session died` при запуске | смотри путь к логу (`/tmp/scrcpy-multi-N.log`) |

### Лицензия

MIT — см. [LICENSE](LICENSE).

Сделал [@daddylock](https://github.com/daddylock)

[scrcpy]: https://github.com/Genymobile/scrcpy
