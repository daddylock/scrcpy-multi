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

### Features

- **Interactive TUI** — run without arguments to get a live dashboard with menus
- **Live Monitoring** — `--monitor` shows battery, temperature, and ping in real-time
- **Auto-Bitrate** — checks ping and automatically drops quality if Wi-Fi is weak
- **Clipboard support** — `--paste-text` and `--paste-clip` push PC clipboard to phone
- **Multi-device** — two phones? three? one window each
- **Auto Wi-Fi promotion** — USB in, Wi-Fi out, cable unplugged in one command
- **Audio forwarding** — `--audio` sends sound to PC (Android 11+)
- **Profiles** — load settings from `config.ini` (`--profile dev`, `--profile recording`)
- **uhid keyboard** — native Cyrillic and special character support out of the box
- **File transfer** — push/pull files and install APKs on all devices at once
- **Auto-reconnect** — if Wi-Fi drops, the window pops back up automatically
- **Modular architecture** — no 600-line spaghetti. Every function has its own file in `lib/`.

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
scrcpy-multi                        # launch interactive TUI menu
scrcpy-multi --monitor              # live dashboard (like htop)
scrcpy-multi --profile dev          # load dev profile from config.ini
scrcpy-multi --audio                # with sound
scrcpy-multi --status               # one-time stats (battery, temp, ping)
scrcpy-multi --doctor               # environment check
scrcpy-multi --watch                # auto-launch on plug-in
scrcpy-multi --stop                 # kill every session
```

### Utilities

```bash
scrcpy-multi --paste-text               # paste PC text to phone
scrcpy-multi --paste-clip               # push PC image to /sdcard/Download/
scrcpy-multi --screenshot ~/Pictures    # take screenshot from all devices
scrcpy-multi --push-file ./file.txt     # push file to all devices
scrcpy-multi --pull-file /sdcard/DCIM   # pull folder from all devices
scrcpy-multi --install-apk app.apk      # install APK on all devices
scrcpy-multi --clean                    # clean temp files and logs
```

### Config & Profiles

Edit `config.ini` in the project root to set up your default flags. Profiles allow you to switch contexts instantly.

```ini
[default]
audio = 0
max_size = 1280
notify = 1
auto_bitrate = 1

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
| **Phone not found** | Run `scrcpy-multi --doctor`. Unlock phone, tap *Allow* on USB prompt. |
| **Cyrillic doesn't type** | `scrcpy` uses `uhid` by default. Press `Alt+K` in the mirror window to open keyboard settings on Android and add the Russian layout. |
| **Input lag over Wi-Fi** | Connect PC and phone to 5GHz. Try `--no-auto-bitrate` and manually set `SCRCPY_MAX_FPS=30`. |
| `device unauthorized` | Unlock phone, tap *Allow* on the USB-debug prompt. |
| `Connection refused` on `:5555` | PC and phone on different subnets — join phone's hotspot. |
| `session died` at launch | Check log path printed above (`/tmp/scrcpy-multi-N.log`). |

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

- **Интерактивный TUI** — запусти без аргументов, чтобы получить меню и живой дашборд
- **Живой мониторинг** — `--monitor` показывает батарею, температуру и пинг в реальном времени
- **Авто-битрейт** — пингует устройство и скидывает качество, если Wi-Fi плохой
- **Работа с буфером** — `--paste-text` и `--paste-clip` кидают текст/картинки с ПК на телефон
- **Мультидевайс** — два телефона? три? — по окну на каждый
- **Авто Wi-Fi** — вставил USB, вынул USB, уже по воздуху, одной командой
- **Передача звука** — `--audio` отправляет звук на ПК (Android 11+)
- **Профили** — загрузка настроек из `config.ini` (`--profile dev`, `--profile recording`)
- **uhid клавиатура** — поддержка кириллицы и спецсимволов из коробки
- **Передача файлов** — push/pull и установка APK на все телефоны разом
- **Авто-реконнект** — если Wi-Fi моргнул, окно само поднимется
- **Модульность** — никакой каши из 600 строк. Каждая функция в своём файле в `lib/`.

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
scrcpy-multi                        # запуск интерактивного TUI-меню
scrcpy-multi --monitor              # живой дашборд (как htop)
scrcpy-multi --profile dev          # загрузить профиль dev из config.ini
scrcpy-multi --audio                # со звуком
scrcpy-multi --status               # разовый статус (батарея, температура, пинг)
scrcpy-multi --doctor               # проверка окружения
scrcpy-multi --watch                # авто-запуск при подключении
scrcpy-multi --stop                 # убить все сессии
```

### Утилиты

```bash
scrcpy-multi --paste-text               # вставить текст с ПК в телефон
scrcpy-multi --paste-clip               # закинуть картинку с ПК в /sdcard/Download/
scrcpy-multi --screenshot ~/Pictures    # скриншот со всех устройств
scrcpy-multi --push-file ./file.txt     # закинуть файл на все телефоны
scrcpy-multi --pull-file /sdcard/DCIM   # скачать папку со всех телефонов
scrcpy-multi --install-apk app.apk      # установить APK на все телефоны
scrcpy-multi --clean                    # очистить временные файлы и логи
```

### Конфиг и Профили

Отредактируй `config.ini` в корне проекта, чтобы задать флаги по умолчанию. Профили позволяют мгновенно переключать контекст.

```ini
[default]
audio = 0
max_size = 1280
notify = 1
auto_bitrate = 1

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
| **Телефон не найден** | Запусти `scrcpy-multi --doctor`. Разблокируй телефон, нажми *Разрешить* на экране. |
| **Кириллица не вводится** | `scrcpy` использует `uhid`. Нажми `Alt+K` в окне трансляции, чтобы открыть настройки физической клавиатуры на Android, и добавь русскую раскладку. |
| **Задержка ввода по Wi-Fi** | Подключи ПК и телефон к сети 5 ГГц. Попробуй `--no-auto-bitrate` и вручную `SCRCPY_MAX_FPS=30`. |
| `device unauthorized` | Разблокируй телефон, нажми *Разрешить* |
| `Connection refused` на `:5555` | ПК и телефон в разных подсетях — подключись к хотспоту телефона |
| `session died` при запуске | Смотри путь к логу (`/tmp/scrcpy-multi-N.log`) |

### Лицензия

MIT — см. [LICENSE](LICENSE).

Сделал [@daddylock](https://github.com/daddylock)

[scrcpy]: https://github.com/Genymobile/scrcpy