#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
FILENAME="boddb_backup_${TIMESTAMP}.sql"
ENC_FILENAME="${FILENAME}.enc"

RAID_DIR="/mnt/raid1-storage"
TRUENAS_DIR="/mnt/truenas-storage"
ZFS_DIR="/mnt/zfs-storage"

# Đọc khóa mã hóa từ .env (Lab 6.9 Encryption AES-256)
ENC_KEY="ProxmoxBookstoreAES256Key2026"
if [ -f .env ] && grep -q "^BACKUP_ENCRYPTION_KEY=" .env; then
    ENC_KEY=$(grep "^BACKUP_ENCRYPTION_KEY=" .env | cut -d= -f2-)
fi

if [ ! -d "$RAID_DIR" ]; then
    echo "[!] Phân vùng RAID 1 $RAID_DIR chưa tồn tại. Đang tạo tạm thư mục..."
    sudo mkdir -p "$RAID_DIR"
    sudo chmod 777 "$RAID_DIR"
fi

echo "======================================================================"
echo " [BÀI 4 & 6] SAO LƯU 3-2-1 + MÃ HÓA AES-256 (BODDB -> RAID1/ZFS/NAS/CLOUD)"
echo "======================================================================"

# Tự động nhận diện chế độ Docker Compose (HA hay Single)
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

echo "=== 1. Xuất dữ liệu PostgreSQL (BODDB) với --clean --if-exists ==="
$DOCKER_CMD exec -T db pg_dump --clean --if-exists -U bookstore_user bookstore > "${RAID_DIR}/${FILENAME}"
echo ">> [Bản sao 1 - RAID 1] Đã lưu SQL: ${RAID_DIR}/${FILENAME}"

echo ""
echo "=== 2. [BÀI 6 - LAB 6.9] Mã hóa bản sao lưu bằng chuẩn AES-256 ==="
openssl enc -aes-256-cbc -salt -pbkdf2 -in "${RAID_DIR}/${FILENAME}" -out "${RAID_DIR}/${ENC_FILENAME}" -pass "pass:${ENC_KEY}"
echo ">> [AES-256 Encrypted] Đã mã hóa tại: ${RAID_DIR}/${ENC_FILENAME}"

echo ""
echo "=== 3. [BÀI 4] Đồng bộ sang TrueNAS NFS Shared Storage & ZFS Mirror ==="
if mountpoint -q "$TRUENAS_DIR" 2>/dev/null || [ -d "$TRUENAS_DIR" ]; then
    cp "${RAID_DIR}/${FILENAME}" "${TRUENAS_DIR}/${FILENAME}"
    cp "${RAID_DIR}/${ENC_FILENAME}" "${TRUENAS_DIR}/${ENC_FILENAME}"
    echo ">> [Bản sao 2 - TrueNAS Shared Storage] Đã lưu vào: ${TRUENAS_DIR}/"
else
    echo ">> [Thông tin] Chưa mount TrueNAS ($TRUENAS_DIR). Chạy 'bash scripts/setup_truenas_storage.sh' để liên kết."
fi

if mountpoint -q "$ZFS_DIR" 2>/dev/null; then
    cp "${RAID_DIR}/${ENC_FILENAME}" "${ZFS_DIR}/${ENC_FILENAME}"
    sudo zfs snapshot "zfspool/bookstore@backup_${TIMESTAMP}" 2>/dev/null || true
    echo ">> [ZFS Mirror + Snapshot] Đã đồng bộ & tạo snapshot zfspool/bookstore@backup_${TIMESTAMP}"
fi

echo ""
echo "=== 4. [BÀI 6 - LAB 6.10] Đồng bộ lên Đám mây Cloud (Dropbox Offsite) ==="
if command -v rclone &>/dev/null && rclone listremotes 2>/dev/null | grep -q "^dropbox:"; then
    echo ">> Đang đẩy file backup đã mã hóa lên Dropbox (thư mục: Bookstore_Backup)..."
    rclone copy "${RAID_DIR}/${ENC_FILENAME}" dropbox:Bookstore_Backup -P
    echo ">> [Bản sao 3 - Cloud Dropbox] Dữ liệu đã được bảo vệ Offsite thành công!"
else
    echo ">> [Lưu ý] Chưa cấu hình remote Dropbox. Chạy 'bash scripts/setup_dropbox.sh' khi muốn liên kết Cloud."
fi

echo ""
echo "=== Danh sách bản backup mới nhất ==="
ls -lh "$RAID_DIR" | grep "boddb_backup" | tail -n 4 || true
