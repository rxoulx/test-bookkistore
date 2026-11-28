#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

RAID_DIR="/mnt/raid1-storage"
TRUENAS_DIR="/mnt/truenas-storage"

ENC_KEY="ProxmoxBookstoreAES256Key2026"
if [ -f .env ] && grep -q "^BACKUP_ENCRYPTION_KEY=" .env; then
    ENC_KEY=$(grep "^BACKUP_ENCRYPTION_KEY=" .env | cut -d= -f2-)
fi

if [ -z "$1" ]; then
    LATEST_BACKUP=$(ls -t "$RAID_DIR"/boddb_backup_*.sql 2>/dev/null | head -n 1 || true)
    if [ -z "$LATEST_BACKUP" ]; then
        LATEST_BACKUP=$(ls -t "$TRUENAS_DIR"/boddb_backup_*.sql 2>/dev/null | head -n 1 || true)
    fi
    if [ -z "$LATEST_BACKUP" ]; then
        LATEST_BACKUP=$(ls -t "$TRUENAS_DIR"/boddb_backup_*.sql.enc 2>/dev/null | head -n 1 || true)
    fi
    if [ -z "$LATEST_BACKUP" ]; then
        echo "[!] Không tìm thấy file backup nào trong $RAID_DIR hoặc $TRUENAS_DIR."
        echo "Cách dùng: bash scripts/restore_boddb.sh [duong_dan_file_sql_hoac_enc]"
        exit 1
    fi
    FILE_TO_RESTORE="$LATEST_BACKUP"
else
    FILE_TO_RESTORE="$1"
fi

echo ">> Đang chuẩn bị khôi phục cơ sở dữ liệu từ: $FILE_TO_RESTORE"

if command -v docker &> /dev/null && docker compose version &> /dev/null; then
    BASE_DOCKER="docker compose"
else
    BASE_DOCKER="sudo docker compose"
fi

if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "bookstore-web1"; then
    DOCKER_CMD="$BASE_DOCKER -f compose.ha.yaml"
else
    DOCKER_CMD="$BASE_DOCKER"
fi

if [[ "$FILE_TO_RESTORE" == *.enc ]]; then
    echo ">> Phát hiện file mã hóa AES-256 (.enc). Đang giải mã tự động..."
    TMP_SQL="/tmp/boddb_decrypted_$(date +%s).sql"
    openssl enc -aes-256-cbc -d -pbkdf2 -in "$FILE_TO_RESTORE" -out "$TMP_SQL" -pass "pass:${ENC_KEY}"
    $DOCKER_CMD exec -T db psql -U bookstore_user -d bookstore < "$TMP_SQL"
    rm -f "$TMP_SQL"
else
    $DOCKER_CMD exec -T db psql -U bookstore_user -d bookstore < "$FILE_TO_RESTORE"
fi

echo ">> [Thành công] Đã khôi phục hoàn chỉnh dữ liệu BODDB vào PostgreSQL!"
