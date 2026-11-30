# scrcpy-multi

> wireless android mirror driver — plug, promote, play

**🇬🇧 [English](#english) · 🇷🇺 [Русский](#русский)**

![shell](https://img.shields.io/badge/shell-bash%20%7C%20powershell-4EAA25)
![platform](https://img.shields.io/badge/platform-linux%20%7C%20windows-lightgrey)
![license](https://img.shields.io/badge/license-MIT-blue)
![version](https://img.shields.io/badge/version-2.1.1-blue)

> ⚠️ **Tested on:** Linux Mint 22 (Ubuntu 24.04 base, `apt`). Windows script is written against
> PowerShell 5.1 + `winget` on Win10/11 but **has not yet been battle-tested** — treat as beta.
> Other package managers (`dnf`, `pacman`, `zypper`, `choco`) are wired in but not verified.
>
> ⚠️ **Проверено на:** Linux Mint 22 (Ubuntu 24.04, `apt`). Windows-скрипт написан под PowerShell 5.1 +
> `winget` на Win10/11, но **ещё не обкатан в бою** — считай бетой. Остальные пакетные менеджеры
> (`dnf`, `pacman`, `zypper`, `choco`) вписаны, но не проверены.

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
| Windows  | `scrcpy-multi.ps1`  | winget                      | 🧪 beta     |

### Features

- **zero-config** — on same Wi-Fi as the phone (or its hotspot), it just works
- **multi-device** — two phones? three? one window each
- **auto Wi-Fi promotion** — USB in, Wi-Fi out, cable unplugged in one command
- **watch mode** — `--watch` auto-launches a window whenever a device appears
- **QR pairing** — `--pair-qr` pairs via QR code (Android 11+, needs `adb-wifi-qr`)
- **log tailing** — `--logs [N]` follows session logs live
- **kill-switch** — `--stop` nukes every session, no `ps aux | grep`
- **doctor** — `--doctor` checks adb, scrcpy, udev and device health
- **table list** — `--list` shows a neat table of devices (serial, model, connection)
- **filtering** — `--only <pat>` / `--exclude <pat>` to run only specific devices
- **custom args** — `--scrcpy-args="--turn-screen-off"` to pass anything to scrcpy
- **forget** — `--forget` wipes local adb keys + stops server (for borrowed phones)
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
scrcpy-multi                        # auto-scan, promote, launch
scrcpy-multi --list                 # what adb currently sees
scrcpy-multi --stop                 # kill every session
scrcpy-multi --watch                # auto-launch on plug-in (3s poll)
scrcpy-multi --logs 1               # tail session 1 log
scrcpy-multi --forget               # wipe adb keys + stop server
scrcpy-multi --pair-qr              # QR pairing (Android 11+)
scrcpy-multi --pair                 # manual pairing (IP:PORT + code)
scrcpy-multi --connect <IP>:5555    # connect to wireless-debugging address
scrcpy-multi --install              # symlink into ~/.local/bin

# dial quality down for weak Wi-Fi
SCRCPY_MAX_SIZE=1024 SCRCPY_BITRATE=2M scrcpy-multi

# use a specific scrcpy binary
SCRCPY_BIN=/path/to/scrcpy scrcpy-multi

# change the MOD modifier (default: Alt) — see Hotkeys below
SCRCPY_SHORTCUT_MOD=lctrl scrcpy-multi
```

#### Windows

```powershell
scrcpy-multi                        # auto-scan, promote, launch
scrcpy-multi -List                  # what adb currently sees
scrcpy-multi -Stop                  # kill every session
scrcpy-multi -Watch -Interval 5     # auto-launch on plug-in
scrcpy-multi -Logs 1                # tail session 1 log
scrcpy-multi -Pair                  # manual pairing
scrcpy-multi -Connect <IP>:5555     # connect to wireless-debugging address
scrcpy-multi -Install               # install to LOCALAPPDATA

$env:SCRCPY_MAX_SIZE=1024; $env:SCRCPY_BITRATE='2M'; scrcpy-multi
$env:SCRCPY_BIN='C:\tools\scrcpy.exe'; scrcpy-multi
$env:SCRCPY_SHORTCUT_MOD='lctrl'; scrcpy-multi
```

### Hotkeys — read this before reporting "hotkeys don't work"

**`MOD` is `Alt`, not `Ctrl`.** This is a deliberate scrcpy design choice: `Ctrl+C` / `Ctrl+V` and
friends are forwarded to the phone so copy-paste works inside Android apps.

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

All shortcuts are **also** available with `Super` (Windows key) instead of `Alt`.

To use `Ctrl` as the modifier instead, set `SCRCPY_SHORTCUT_MOD`:

```bash
SCRCPY_SHORTCUT_MOD=lctrl scrcpy-multi    # left Ctrl
SCRCPY_SHORTCUT_MOD=rctrl scrcpy-multi    # right Ctrl
```

⚠️ Warning: in this mode **all** `Ctrl+...` shortcuts are captured by scrcpy and no longer reach
the phone.

### Wireless debugging: where to find it

- **Android 11+ required** — on older versions the menu item does not exist.
- **Tecno / HiOS / Infinix / itel**: `Settings → System → Developer options → Wireless debugging`
  (not under *About phone*). On some HiOS builds it only appears **after** the phone has been
  connected to Wi-Fi at least once as a client.
- **Samsung**: `Settings → Developer options → Wireless debugging`
- **Pixel / AOSP**: `Settings → System → Developer options → Wireless debugging`

#### Hotspot caveat

On Android 11+, **Wireless debugging only activates when the phone is a Wi-Fi *client*,** not a
hotspot. If the phone is sharing its internet, the toggle may be greyed out or simply not work.

**Workaround (works on every Android version):**

1. plug the phone in via **USB** once,
2. run `scrcpy-multi` — it will do `adb tcpip 5555` + `adb connect <ip>:5555` for you,
3. unplug USB — the phone stays reachable over Wi-Fi.

`--pair-qr` relies on mDNS, which **may not work** behind a hotspot or on networks with client
isolation. If QR pairing hangs, fall back to the USB workflow above.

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
| `device unauthorized` | unlock phone, tap *Allow* on the USB-debug prompt |
| `Connection refused` on `:5555` | PC and phone on different subnets — join phone's hotspot |
| `scrcpy: unrecognized option` | old packaged version; static build is preferred |
| Window opens but black | close games/camera on phone, they grab the screen |
| `session died` at launch | check the log path printed above |
| **`Alt+H` etc. do nothing** | use `Alt`, not `Ctrl` — MOD is Alt. Ensure the scrcpy window has focus |
| **Hotkeys still dead** | `SCRCPY_SHORTCUT_MOD=lctrl scrcpy-multi` then use `Ctrl+...` |
| **Wireless debugging missing** | Android 11+ required. On Tecno: `Settings → System → Developer options` |
| **Wireless debugging grey in hotspot** | expected — see *Hotspot caveat* above; use the USB workflow |
| **QR pairing hangs forever** | mDNS is blocked (hotspot / client isolation). Use `--pair` + IP:PORT or USB |
| **Want to forget a borrowed phone** | `scrcpy-multi --forget`, then on the phone *Revoke USB debugging authorizations* |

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
- **watch mode** — `--watch` сам открывает окно, когда появляется устройство
- **QR-спаривание** — `--pair-qr` через QR-код (Android 11+, нужен `adb-wifi-qr`)
- **логи** — `--logs [N]` следит за логом сессии в реальном времени
- **kill-switch** — `--stop` убивает все сессии, без `ps aux | grep`
- **forget** — `--forget` стирает локальные adb-ключи (для чужих телефонов)
- **флаги под версию** — работает со scrcpy 1.22+ и 2.x+
- **self-install** — `--install` кладёт команду в PATH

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
scrcpy-multi                        # автоскан, промоушен, запуск
scrcpy-multi --list                 # что сейчас видит adb
scrcpy-multi --stop                 # убить все сессии
scrcpy-multi --watch                # авто-запуск при подключении
scrcpy-multi --logs 1               # tail лога сессии 1
scrcpy-multi --forget               # стереть adb-ключи + stop server
scrcpy-multi --pair-qr              # QR-спаривание (Android 11+)
scrcpy-multi --pair                 # ручное спаривание (IP:PORT + код)
scrcpy-multi --connect <IP>:5555    # подключиться к адресу wireless debugging
scrcpy-multi --install              # симлинк в ~/.local/bin

# слабый Wi-Fi
SCRCPY_MAX_SIZE=1024 SCRCPY_BITRATE=2M scrcpy-multi

# конкретный бинарник
SCRCPY_BIN=/путь/к/scrcpy scrcpy-multi

# сменить модификатор (по умолчанию Alt) — см. «Горячие клавиши»
SCRCPY_SHORTCUT_MOD=lctrl scrcpy-multi
```

#### Windows

```powershell
scrcpy-multi                        # автоскан, промоушен, запуск
scrcpy-multi -List                  # что сейчас видит adb
scrcpy-multi -Stop                  # убить все сессии
scrcpy-multi -Watch -Interval 5     # авто-запуск при подключении
scrcpy-multi -Logs 1                # tail лога сессии 1
scrcpy-multi -Pair                  # ручное спаривание
scrcpy-multi -Connect <IP>:5555     # подключиться к адресу wireless debugging
scrcpy-multi -Install               # поставить в LOCALAPPDATA

$env:SCRCPY_MAX_SIZE=1024; $env:SCRCPY_BITRATE='2M'; scrcpy-multi
$env:SCRCPY_BIN='C:\tools\scrcpy.exe'; scrcpy-multi
$env:SCRCPY_SHORTCUT_MOD='lctrl'; scrcpy-multi
```

### Горячие клавиши — прочитай до того, как писать «хоткеи не работают»

**`MOD` — это `Alt`, а не `Ctrl`.** Так задумано в scrcpy: `Ctrl+C` / `Ctrl+V` и прочие
отправляются на телефон, чтобы копипаста работала в Android-приложениях.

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

Все хоткеи работают **и** с клавишей `Super` (Windows) вместо `Alt`.

Если хочется `Ctrl` — задай `SCRCPY_SHORTCUT_MOD`:

```bash
SCRCPY_SHORTCUT_MOD=lctrl scrcpy-multi    # левый Ctrl
SCRCPY_SHORTCUT_MOD=rctrl scrcpy-multi    # правый Ctrl
```

⚠️ Внимание: в этом режиме **все** `Ctrl+...` перехватываются scrcpy и до телефона не доходят.

### Wireless debugging: где искать

- **Нужен Android 11+** — на более старых версиях пункта просто нет.
- **Tecno / HiOS / Infinix / itel**: `Настройки → Система → Для разработчиков → Wireless debugging`
  (не в «О телефоне»). На некоторых HiOS пункт появляется только **после** того, как телефон
  хотя бы раз подключится к Wi-Fi как клиент.
- **Samsung**: `Настройки → Для разработчиков → Wireless debugging`
- **Pixel / AOSP**: `Настройки → Система → Для разработчиков → Wireless debugging`

#### Нюанс с хотспотом

На Android 11+ **Wireless debugging работает только когда телефон — клиент Wi-Fi,** а не точка
доступа. Если телефон раздаёт интернет, переключатель может быть неактивен или просто не работать.

**Обходной путь (работает на любой версии Android):**

1. подключи телефон по **USB** один раз,
2. запусти `scrcpy-multi` — он сам сделает `adb tcpip 5555` + `adb connect <ip>:5555`,
3. вытащи USB — телефон останется доступен по Wi-Fi.

`--pair-qr` использует mDNS, который **может не работать** за хотспотом или в сетях с изоляцией
клиентов. Если QR-спаривание зависает — вернись к схеме с USB выше.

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
| **`Alt+H` и прочие не работают** | используй `Alt`, а не `Ctrl` — MOD это Alt. Убедись, что окно scrcpy в фокусе |
| **Хоткеи всё равно мертвы** | `SCRCPY_SHORTCUT_MOD=lctrl scrcpy-multi` → используй `Ctrl+...` |
| **Wireless debugging не находится** | нужен Android 11+. На Tecno: `Настройки → Система → Для разработчиков` |
| **Wireless debugging серый в хотспоте** | это норма — см. *Нюанс с хотспотом*; используй схему с USB |
| **QR-спаривание висит** | mDNS блокируется (хотспот / изоляция). Используй `--pair` + IP:PORT или USB |
| **Забыть чужой телефон** | `scrcpy-multi --forget`, потом на телефоне *Отозвать авторизации отладки по USB* |

### Лицензия

MIT — см. [LICENSE](LICENSE).

Сделал [@daddylock](https://github.com/daddylock)

[scrcpy]: https://github.com/Genymobile/scrcpy

