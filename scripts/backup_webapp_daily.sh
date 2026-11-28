#!/bin/bash
set -e

# ==============================================================================
# ĐỒ ÁN CUỐI KỲ - PHẦN 6: BACKUP POLICY HẰNG NGÀY CHO WEB & APPLICATION
# (Database: Hourly | Web & App: Daily -> RAID 1, TrueNAS NFS, ZFS, Dropbox)
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
ARCHIVE_NAME="bookstore_webapp_daily_${TIMESTAMP}.tar.gz"
ENC_NAME="${ARCHIVE_NAME}.enc"

RAID_DIR="/mnt/raid1-storage"
TRUENAS_DIR="/mnt/truenas-storage"
ZFS_DIR="/mnt/zfs-storage"

ENC_KEY="ProxmoxBookstoreAES256Key2026"
if [ -f .env ] && grep -q "^BACKUP_ENCRYPTION_KEY=" .env; then
    ENC_KEY=$(grep "^BACKUP_ENCRYPTION_KEY=" .env | cut -d= -f2-)
fi

sudo mkdir -p "$RAID_DIR"
sudo chmod 777 "$RAID_DIR"

echo "======================================================================"
echo " [ĐỒ ÁN CUỐI KỲ - PHẦN 6] SAO LƯU HẰNG NGÀY WEB & APPLICATION (DAILY)"
echo "======================================================================"

echo ">> 1. Đóng gói cấu hình Nginx, Docker Compose, Monitoring & Mã nguồn Web..."
tar -czf "${RAID_DIR}/${ARCHIVE_NAME}" \
    --exclude='web/src/vendor' \
    --exclude='web/src/node_modules' \
    --exclude='.git' \
    compose.yaml compose.ha.yaml nginx monitoring scripts web/Dockerfile web/src/routes web/src/app web/src/config 2>/dev/null || true

echo ">> 2. Mã hóa bản sao lưu Web/App bằng chuẩn AES-256..."
openssl enc -aes-256-cbc -salt -pbkdf2 \
    -in "${RAID_DIR}/${ARCHIVE_NAME}" \
    -out "${RAID_DIR}/${ENC_NAME}" \
    -pass "pass:${ENC_KEY}"

echo ">> [RAID 1] Đã lưu: ${RAID_DIR}/${ENC_NAME}"

if mountpoint -q "$TRUENAS_DIR" 2>/dev/null || [ -d "$TRUENAS_DIR" ]; then
    cp "${RAID_DIR}/${ENC_NAME}" "${TRUENAS_DIR}/${ENC_NAME}"
    echo ">> [TrueNAS NFS] Đã đồng bộ: ${TRUENAS_DIR}/${ENC_NAME}"
fi

if mountpoint -q "$ZFS_DIR" 2>/dev/null; then
    cp "${RAID_DIR}/${ENC_NAME}" "${ZFS_DIR}/${ENC_NAME}"
    echo ">> [ZFS Mirror] Đã đồng bộ: ${ZFS_DIR}/${ENC_NAME}"
fi

if command -v rclone &>/dev/null && rclone listremotes 2>/dev/null | grep -q "^dropbox:"; then
    rclone copy "${RAID_DIR}/${ENC_NAME}" dropbox:Bookstore_Backup -P
    echo ">> [Cloud Dropbox] Đã đẩy bản sao Web/App Daily lên Cloud!"
fi

echo ">> Dọn bớt file tar chưa mã hóa để tiết kiệm dung lượng (giữ lại file .enc an toàn)..."
rm -f "${RAID_DIR}/${ARCHIVE_NAME}"
ls -lh "${RAID_DIR}/${ENC_NAME}"
echo "======================================================================"
