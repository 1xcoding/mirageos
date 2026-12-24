#!/usr/bin/env bash
set -euo pipefail

# --- Пользователь live и sudo без пароля ---
if ! id -u live >/dev/null 2>&1; then
    getent group wheel >/dev/null || groupadd -r wheel
    useradd -M -u 1000 -d /home/live -G wheel -s /bin/bash -c "Mirage OS Live" live
    mkdir -p /home/live/Desktop /home/live/.config/fastfetch
fi
passwd -d live >/dev/null

chmod 440 /etc/sudoers.d/10-wheel
chmod 755 /usr/local/bin/mirage-installer /usr/local/bin/neofetch
chmod 755 /home/live/Desktop/mirage-install.desktop
chown -R live:live /home/live

# --- Брендинг Mirage OS в live-окружении ---
install -Dm644 /usr/local/share/mirage-os/os-release /usr/lib/os-release
ln -sf ../usr/lib/os-release /etc/os-release
install -Dm644 /usr/local/share/mirage-os/fastfetch-config.jsonc /etc/fastfetch/config.jsonc
install -Dm644 /usr/local/share/mirage-os/fastfetch-config.jsonc /root/.config/fastfetch/config.jsonc
install -Dm644 /usr/local/share/mirage-os/fastfetch-config.jsonc /home/live/.config/fastfetch/config.jsonc
chown -R live:live /home/live/.config
