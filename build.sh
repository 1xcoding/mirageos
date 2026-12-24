#!/usr/bin/env bash
# Воспроизводимая сборка загрузочного Live ISO на базе официального профиля archiso releng.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config.env
source "${SCRIPT_DIR}/config.env"

export SOURCE_DATE_EPOCH

if (( EUID != 0 )); then
    printf 'Запускайте от root: sudo "%s"\n' "$0" >&2
    exit 1
fi

command -v mkarchiso >/dev/null || {
    printf 'Не найден mkarchiso. Установите: pacman -S archiso\n' >&2
    exit 1
}

OUT_DIR="${SCRIPT_DIR}/out"
WORK_DIR="${SCRIPT_DIR}/work"

rm -rf -- "${WORK_DIR}"
mkdir -p -- "${OUT_DIR}"

mkarchiso -v \
    -A "${ISO_APPLICATION}" \
    -D "${INSTALL_DIR}" \
    -L "${ISO_LABEL}" \
    -P "${ISO_PUBLISHER}" \
    -w "${WORK_DIR}" \
    -o "${OUT_DIR}" \
    "${SCRIPT_DIR}/profile"

ISO_FILE="${OUT_DIR}/${ISO_NAME}-${ISO_VERSION}-x86_64.iso"
if [[ ! -f "${ISO_FILE}" ]]; then
    printf 'Ожидаемый ISO не найден: %s\n' "${ISO_FILE}" >&2
    ls -la -- "${OUT_DIR}" >&2
    exit 1
fi

(
    cd -- "${OUT_DIR}"
    sha256sum -- "$(basename -- "${ISO_FILE}")" > SHA256SUMS
)

printf '\nГотово: %s\n' "${ISO_FILE}"
printf 'Контрольная сумма: '; cat -- "${OUT_DIR}/SHA256SUMS"
