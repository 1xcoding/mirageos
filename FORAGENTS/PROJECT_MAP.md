# Карта проекта Mirage OS

Корень проекта: `/home/bgd/custom-arch-iso`.
Ниже — что за что отвечает и где это менять.

## Верхний уровень

| Путь | Назначение |
|---|---|
| `config.env` | Параметры релиза: `ARCHIVE_DATE`, `SOURCE_DATE_EPOCH`, `ISO_NAME=mirage-os`, `INSTALL_DIR=mirage`, `ISO_VERSION=2026.12.20`, `ISO_LABEL=MIRAGE_2026`, `ISO_PUBLISHER`, `ISO_APPLICATION`, версия/коммит upstream archiso. |
| `build.sh` | Воспроизводимая сборка ISO. Проверяет root и `mkarchiso`, удаляет `work/`, создаёт `out/`, вызывает `mkarchiso -A … -D "${INSTALL_DIR}" -L … -P … -w work -o out profile`, проверяет наличие `out/${ISO_NAME}-${ISO_VERSION}-x86_64.iso`, пишет `out/SHA256SUMS`. |
| `profile/` | Профиль archiso (основные исходники ISO). |
| `out/` | Готовая сборка: `mirage-os-2026.12.20-x86_64.iso` (1,9 ГБ) и `SHA256SUMS`. Владелец — root. |
| `work/` | Временные файлы mkarchiso (~7,2 ГБ): распакованный airootfs, efiboot.img, squashfs, лог сборки. Можно удалить при необходимости. |
| `FORAGENTS/` | Документация для агентов: этот файл и `README.md`. |
| `docs/` | Сайт-презентация Mirage OS (`docs/index.html`, один самодостаточный файл). |

## Профиль archiso: `profile/`

| Путь | Назначение |
|---|---|
| `profiledef.sh` | Метаданные ISO и параметры mkarchiso: `iso_name`, `iso_label`, `iso_publisher`, `iso_application`, `iso_version`, `install_dir="mirage"`, `bootmodes=('bios.syslinux' 'uefi.systemd-boot')`, `pacman_conf`, squashfs-параметры, `file_permissions`. Значение `install_dir` должно совпадать с `INSTALL_DIR` в `config.env` и соответствовать `[a-z0-9]+`. |
| `pacman.conf` | Конфиг pacman для сборки Live-образа. Репозитории прибиты к снимку `archive.archlinux.org/repos/2026/12/20` (синхронно с `ARCHIVE_DATE`/`SOURCE_DATE_EPOCH`). |
| `packages.x86_64` | Пакеты Live-образа: база, KDE Plasma + SDDM, Firefox, сеть (NetworkManager, iwd, wpa_supplicant), Bluetooth, PipeWire, Xorg, утилиты, `dialog`, `reflector`, `arch-install-scripts`, `gptfdisk`, `limine`, `fastfetch`, `pciutils`, `usbutils`, `archlinux-keyring`, шрифты. |
| `packages.aarch64` | Upstream-список для ARM; в текущей x86_64-сборке не используется. |
| `bootstrap_packages` | Пакеты для bootstrap-архива: `arch-install-scripts`, `base`. |
| `efiboot/loader/loader.conf`, `efiboot/loader/entries/*.conf` | Меню systemd-boot в UEFI-загрузке Live-ISO (`title Mirage OS Live …`, параметры `archisobasedir=%INSTALL_DIR% archisosearchuuid=%ARCHISO_UUID%`). |
| `syslinux/*.cfg`, `syslinux/splash.png` | Меню BIOS-загрузки Live-ISO (`MENU TITLE Mirage OS`, `archiso_sys-linux.cfg` и др.); заголовки переименованы. |
| `grub/*` | Upstream-конфиги GRUB (в `bootmodes` не подключён; заголовки переименованы на случай включения). |

## `profile/airootfs/` — содержимое Live-образа

### Конфигурация Live-системы (`etc/`)

| Путь | Назначение |
|---|---|
| `etc/hostname` | Имя Live-хоста: `mirage-live`. |
| `etc/locale.conf` | `LANG=C.UTF-8` (Live). |
| `etc/motd` | Приветствие Live-системы: как запустить установщик, Wi-Fi, что будет установлено. |
| `etc/passwd` | Только `root` (shell `/bin/bash`). Пользователь `live` создаётся при сборке. |
| `etc/shadow` | Пустой пароль root в Live. |
| `etc/sudoers.d/10-wheel` | `%wheel ALL=(ALL:ALL) NOPASSWD: ALL` (только Live; права 440 задаёт `profiledef.sh`). |
| `etc/sddm.conf.d/10-mirage-autologin.conf` | Автологин SDDM: пользователь `live`, сессия `plasma.desktop`. |
| `etc/systemd/system/multi-user.target.wants/systemd-resolved.service` | Включает `systemd-resolved` в Live (обслуживает `/etc/resolv.conf`). |
| `etc/pacman.d/mirrorlist` | Пин-снимок репозиториев для Live (заменяется установщиком через reflector). |
| `etc/pacman.d/hooks/*.hook` | Upstream-хуки archiso (раскомментирование HTTPS-зеркал и удаление служебных хуков из airootfs). |
| `etc/systemd/system/*` | `pacman-init.service`, `etc-pacman.d-gnupg.mount`, `choose-mirror.service`; симлинки `multi-user.target.wants/sddm.service`, `NetworkManager.service` и др. |
| `etc/systemd/journald.conf.d/`, `logind.conf.d/` | Volatile-журнал и запрет сна/гибернации в Live. |
| `etc/mkinitcpio.conf.d/archiso.conf` | HOOKS/COMPRESSION для initramfs Live-образа. |

### Пользователь и рабочий стол

| Путь | Назначение |
|---|---|
| `home/live/Desktop/mirage-install.desktop` | Значок «Установить Mirage OS» на рабочем столе: `konsole --hold -e sudo /usr/local/bin/mirage-installer`. |
| `usr/share/applications/mirage-installer.desktop` | Та же запись в меню приложений. |
| `root/customize_airootfs.sh` | Выполняется mkarchiso при сборке: создаёт `live` (uid 1000, группа wheel, `-M`, `/home/live`), снимает пароль `live`, выставляет права, раскладывает `/etc/os-release` (через `/usr/lib/os-release`), конфиг fastfetch в `/etc`, `/root/.config`, `/home/live/.config`. |

### Установщик и утилиты

| Путь | Назначение |
|---|---|
| `usr/local/bin/mirage-installer` | **Главный установщик.** Диалоговый TUI на `dialog`. Логика — в `main()`: `detect_live_disk` (исключает флешку Live), `ensure_dns` (systemd-resolved + резервные nameserver), `ensure_network`, `sync_time`, `select_mirrors` (reflector/официальный список + параллельная проверка зеркал, только ответившие), `select_disk` (меню дисков + подтверждение словом `ERASE`), `select_bootloader` (UEFI: systemd-boot/Limine; BIOS: Limine), `detect_hardware` (микрокод CPU, GPU NVIDIA/AMD/Intel), `ask_config` (часовой пояс, пользователь, пароли root/пользователя), `confirm_installation`, `partition_disk` (GPT: FAT32 `/boot` 1G + ext4 root; в BIOS ещё 1 МиБ ef02), `build_package_list` (из `packages.target` + драйверы), `install_system` (pacstrap с чистым pacman.conf, fstab, mirrorlist), `configure_target` (локаль ru_RU/en_US, hostname `mirage`, hosts, брендинг, sudoers, пользователь, chpasswd, службы sddm/NetworkManager/bluetooth, mkinitcpio -P), `configure_boot` (systemd-boot или Limine, efibootmgr / limine bios-install), `finish` (umount, сводка, reboot). Журнал: `/var/log/mirage-install.log`. |
| `usr/local/bin/neofetch` | Обёртка `fastfetch --config /etc/fastfetch/config.jsonc "$@"` (пакета neofetch в Arch нет). |
| `usr/local/bin/choose-mirror` | Upstream: выбор зеркала из параметра ядра `mirror=` (используется `choose-mirror.service`). |
| `usr/local/bin/Installation_guide` | Upstream: открывает Wiki Arch (Live). |
| `usr/local/bin/livecd-sound` | Upstream: настройка звука Live. |

### Брендинг Mirage OS

| Путь | Назначение |
|---|---|
| `usr/local/share/mirage-os/os-release` | `NAME=PRETTY_NAME="Mirage OS"`, `ID=mirage`, `ID_LIKE=arch`, `VERSION_ID=2026.12.20`. Устанавливается в `/usr/lib/os-release` Live и целевой системы; `/etc/os-release` — симлинк на него. |
| `usr/local/share/mirage-os/logo.txt` | ASCII-логотип Mirage OS для fastfetch (цвета `$1`–`$3`). |
| `usr/local/share/mirage-os/fastfetch-config.jsonc` | Конфиг fastfetch: логотип из `/usr/share/mirage-os/logo.txt`, цвета cyan/blue/white, модули (OS, Host, Kernel, CPU, GPU, Memory и т.д.). |
| `usr/local/share/mirage-os/packages.target` | Список пакетов устанавливаемой системы: base, linux, KDE Plasma, SDDM, Firefox, сеть, звук, утилиты, fastfetch, limine, шрифты. Драйверы CPU/GPU добавляются установщиком отдельно. |

## Потоки

### Сборка ISO
```
config.env + build.sh
        │
        ▼
mkarchiso -D "mirage" -L "MIRAGE_2026" -A … -P … profile/
        │
        ├─ устанавливает пакеты из packages.x86_64 в корень Live-образа (chrony? no — по снимку 2026/12/20)
        ├─ копирует profile/airootfs/ в корень образа
        ├─ применяет file_permissions из profiledef.sh
        ├─ запускает /root/customize_airootfs.sh (пользователь live + брендинг)
        ├─ строит squashfs airootfs
        ├─ собирает boot (BIOS syslinux + EFI systemd-boot) с install_dir=mirage
        └─ создаёт out/mirage-os-2026.12.20-x86_64.iso + SHA256SUMS
```

### Загрузка Live и установка
```
USB ISO → меню syslinux (BIOS) / systemd-boot (UEFI), заголовок «Mirage OS Live»
        → Systemd: choose-mirror (если mirror=), pacman-init, NetworkManager, SDDM
        → автологин live в KDE Plasma (сессия plasma.desktop)
        → значок «Установить Mirage OS» → konsole → sudo mirage-installer
        → сеть → reflector → выбор диска → загрузчик → определение железа →
          часовой пояс/пользователь/пароли → разметка → pacstrap →
          настройка и брендинг → загрузчик → umount → reboot
```

## Где менять брендинг

| Что | Файлы |
|---|---|
| Имя ISO, метка, издатель, версия | `config.env`, `profile/profiledef.sh` |
| install_dir | `config.env` (`INSTALL_DIR`), `profile/profiledef.sh` (`install_dir`), `build.sh` (`-D`) |
| Имя Live-хоста | `profile/airootfs/etc/hostname` |
| Имя установленной системы (hostname) | `mirage-installer`, функция `configure_target` (`mirage`) |
| `/etc/os-release` | `profile/airootfs/usr/local/share/mirage-os/os-release` |
| MOTD/issue | `profile/airootfs/etc/motd`, `mirage-installer` (`configure_target`) |
| ASCII-логотип и fastfetch | `profile/airootfs/usr/local/share/mirage-os/logo.txt`, `fastfetch-config.jsonc` |
| Заголовки меню загрузки | `profile/efiboot/loader/entries/*.conf`, `profile/syslinux/*.cfg`, `profile/grub/*` |
| Тексты установщика | `mirage-installer` (`TITLE`, сообщения `dialog`, `finish`) |
| Сайт | `docs/index.html` |

## Известные особенности

- `out/` и `work/` — root-owned; `work/` можно удалить после сборки (7,2 ГБ).
- В BIOS-режиме доступен только Limine; `systemd-boot` — только UEFI.
- Limine читает только FAT32/ISO9660: отдельный FAT32 `/boot` обязателен.
- В `/etc/passwd` Live нет пользователя `live` до запуска `customize_airootfs.sh` — это нормально.
- Пакеты `neofetch`, `noto-fonts-cyrillic`, `nvidia`, `nvidia-dkms` отсутствуют в репозиториях Arch на 2026-12-20; используются `fastfetch`, `noto-fonts`, `nvidia-open`.
- Сборка воспроизводимая: репозитории прибиты к `2026/12/20`, `SOURCE_DATE_EPOCH=1797724800`.
