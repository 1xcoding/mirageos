# Mirage OS — руководство для ИИ-агентов

Проект: собственный Live/Install ISO-дистрибутив **Mirage OS** на базе Arch Linux
(профиль archiso `v92`, releng). Пользователь загружается с флешки в KDE Plasma,
запускает установщик с рабочего стола и получает обычную систему с брендингом
Mirage OS.

Текущее состояние (проверено 2026-12-24):

- ISO собран: `out/mirage-os-2026.12.20-x86_64.iso` (1,9 ГБ).
- `sha256sum -c out/SHA256SUMS` — «ЦЕЛ».
- SHA-256: `b529014366400d37fd6c950e5b0ea68103e149f7868346459c191e32df576b87`.
- `work/` — временные артефакты сборки (~7,2 ГБ), их можно удалить, если не идёт сборка.

## Что делать в первую очередь

1. Прочитайте `FORAGENTS/PROJECT_MAP.md` — там карта всех файлов и потоков.
2. Не переименовывайте и не переставляйте ключевые файлы без необходимости:
   на пути завязаны `profiledef.sh`, `build.sh` и установщик.
3. Вносите изменения в исходники в `profile/airootfs/...`, `profile/...`,
   `config.env`, `build.sh`.
4. После правок выполните проверки из раздела «Проверка».
5. Соберите ISO и убедитесь, что `out/SHA256SUMS` обновился.
6. Если меняете поведение или брендинг — обновите `docs/index.html`
   (сайт) и эту документацию.

## Сборка

Требования: Arch Linux (или производная), пакет `archiso`, root-права,
интернет (сборка идёт по пин-снимку архивов Arch на 2026-12-20).

```bash
cd /home/bgd/custom-arch-iso
sudo ./build.sh
```

Результат:

- `out/mirage-os-2026.12.20-x86_64.iso`
- `out/SHA256SUMS`

`build.sh` удаляет `work/`, создаёт `out/`, вызывает `mkarchiso` с аргументами
из `config.env` и сам проверяет наличие ISO и пишет контрольную сумму.

## Проверка после изменений

Обязательный минимум (без сборки):

```bash
cd /home/bgd/custom-arch-iso

# 1. Синтаксис скриптов
for f in build.sh profile/profiledef.sh \
         profile/airootfs/root/customize_airootfs.sh \
         profile/airootfs/usr/local/bin/mirage-installer \
         profile/airootfs/usr/local/bin/neofetch; do
  bash -n "$f" || echo "FAIL: $f"
done

# 2. JSON-конфиг fastfetch
python3 -c "import json; json.load(open('profile/airootfs/usr/local/share/mirage-os/fastfetch-config.jsonc'))"

# 3. Все файлы из file_permissions существуют
grep -oE '\["/[^"]+"\]' profile/profiledef.sh | tr -d '[]"' | while read -r f; do
  [ -e "profile/airootfs$f" ] || echo "MISSING profile/airootfs$f"
done
```

После сборки:

```bash
cd out && sha256sum -c SHA256SUMS
```

Проверка имён пакетов (репозитории Arch меняются; особенно важно для новых
пакетов в `packages.x86_64` и `packages.target`):

```bash
pkg=имя_пакета
curl -fsS "https://archlinux.org/packages/search/json/?name=$pkg" \
  | python3 -c "import sys,json; r=json.load(sys.stdin).get('results',[]); print(r[0]['repo'] if r else 'NOT FOUND')"
```

## Правила и ограничения

- `install_dir` в `profiledef.sh` и `INSTALL_DIR` в `config.env` должны
  совпадать и содержать только `[a-z0-9]`. Сейчас это `mirage`.
  В `build.sh` параметр `-D` получает `INSTALL_DIR`, а не `ISO_NAME`
  (в `ISO_NAME` есть дефис — валидатор mkarchiso его не пропустит).
- `iso_label` ограничен: сейчас `MIRAGE_2026` (11 символов). Не удлиняйте
  без проверки ограничений ISO/FAT.
- Limine поддерживает только FAT/ISO9660, поэтому `/boot` — отдельный
  FAT32-раздел (1 ГиБ) и в UEFI, и в BIOS. В BIOS дополнительно создаётся
  раздел 1 МиБ с типом `ef02` (BIOS boot для `limine bios-install`).
- `systemd-boot` доступен только в UEFI; в BIOS установщик ставит только Limine.
- Пакета `neofetch` в репозиториях Arch нет (на 2026-12-20). Команда
  `neofetch` — это обёртка `/usr/local/bin/neofetch` над `fastfetch`
  с конфигом `/etc/fastfetch/config.jsonc` и логотипом
  `/usr/share/mirage-os/logo.txt`. Не добавляйте `neofetch` в списки пакетов.
- Пакета `noto-fonts-cyrillic` в репозиториях нет — не возвращайте его.
- `nvidia`/`nvidia-dkms` в репозиториях отсутствуют; для NVIDIA используется
  `nvidia-open` только для Turing и новее, старые карты — nouveau (в составе mesa).
- Пользователь `live` создаётся во время сборки ISO скриптом
  `customize_airootfs.sh`, в Live у группы `wheel` sudo без пароля
  (`/etc/sudoers.d/10-wheel`). В установленной системе установщик перезаписывает
  sudoers обычным правилом `%wheel ALL=(ALL:ALL) ALL`.
- Пароли в установщике передаются через stdin (`chpasswd`), не через аргументы.
- Опции `dialog` (`--default-item`, `--yes-label`, `--no-label`, `--insecure` и т.п.)
  должны идти **до** виджета (`--menu`/`--yesno`/`--passwordbox`), а не после его
  аргументов: dialog 1.3 в Live иначе падает с кодом 255 («Expected at least 5
  tokens for --menu, have 4»), и установщик показывает «Установка отменена.».
- Не запускайте сборку от обычного пользователя: `build.sh` требует root.
  Запуск `mkarchiso` от root ожидаем для этого сценария (скрипт сам проверяет EUID).
- `out/` и `work/` принадлежат root; для удаления/очистки может понадобиться sudo.
- `profile/packages.aarch64` и `profile/grub/*` оставлены от upstream-профиля
  archiso и в текущей x86_64-сборке не используются (bootmodes: `bios.syslinux`,
  `uefi.systemd-boot`), но если будете трогать меню — проверяйте и их.

## Частые задачи

### Добавить пакет в Live-систему
Отредактируйте `profile/packages.x86_64` (только проверенные имена), затем
пересоберите ISO. Для установщика пакеты Live должны включать `dialog`,
`reflector`, `arch-install-scripts`, `gptfdisk`, `dosfstools`, `e2fsprogs`,
`pciutils`, `archlinux-keyring`.

### Добавить пакет в устанавливаемую систему
Отредактируйте `profile/airootfs/usr/local/share/mirage-os/packages.target`
(или логику определения драйверов в `mirage-installer`, функция
`detect_hardware`). Список читается установщиком из Live-образа.

### Изменить название/брендинг
См. таблицу в `FORAGENTS/PROJECT_MAP.md` («Где менять брендинг»).
Проверьте `config.env`, `profiledef.sh`, `os-release`, `motd`, `logo.txt`,
конфиги загрузчиков и `docs/index.html`.

### Изменить установщик
Основной файл: `profile/airootfs/usr/local/bin/mirage-installer`.
Функции вызываются из `main()` по порядку:
`detect_live_disk → ensure_dns → ensure_network → sync_time → select_mirrors →
write_live_pacman_conf → select_disk → select_bootloader → detect_hardware →
ask_config → confirm_installation → partition_disk → build_package_list →
install_system → configure_target → configure_boot → finish`.
Выбор зеркал (`select_mirrors`): получает кандидатов через `reflector`, при
неудаче — официальный `https://archlinux.org/mirrorlist/all/https/`, затем
параллельно проверяет каждое зеркало запросом `core/os/x86_64/core.db` (curl -4)
и оставляет только ответившие (топ-10 по скорости). DNS в Live обеспечивает
`systemd-resolved` (включён в профиле), плюс `ensure_dns` в установщике.
Подтверждение стирания диска — словом `ERASE` (принимается и `СТЕРЕТЬ`).
Прогресс длительных шагов (`reflector`, `pacstrap`, chroot-настройка) идёт
через `run_box` (`dialog --prgbox`), журнал — `/var/log/mirage-install.log`
в Live-системе.

### Пересобрать только сайт
Сайт статический: `docs/index.html` (один самодостаточный файл, без внешних
зависимостей). Проверка:

```bash
multitool-node --skill websites site.cjs check docs/index.html
```

Если `multitool-node` недоступен — проверьте HTML вручную (см. раздел ниже)
и укажите это в отчёте.

## Definition of done

- [ ] Изменённые shell-скрипты проходят `bash -n`.
- [ ] JSON-файлы парсятся.
- [ ] Все новые пакеты существуют в репозиториях Arch.
- [ ] `profiledef.sh` и `config.env` согласованы (`install_dir = INSTALL_DIR`,
      имя и метка ISO).
- [ ] `sudo ./build.sh` завершился успешно, `out/SHA256SUMS` проверен.
- [ ] `docs/index.html` не ссылается на внешние CDN и открывается офлайн.
- [ ] Обновлены `FORAGENTS/README.md`, `FORAGENTS/PROJECT_MAP.md` при
      изменении структуры или поведения.
