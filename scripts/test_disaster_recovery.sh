#!/bin/bash
set -e

# ==============================================================================
# BÀI 6 (LAB 6.15): DIỄN TẬP KHÔI PHỤC THẢM HỌA (DISASTER RECOVERY SIMULATION)
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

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

echo "======================================================================"
echo " [BÀI 6 - LAB 6.15] DIỄN TẬP KHÔI PHỤC THẢM HỌA (DISASTER RECOVERY)"
echo "======================================================================"

echo ">> Bước 1: Tạo bản sao lưu chuẩn trước khi giả lập sự cố..."
bash scripts/backup_boddb.sh

echo ""
echo ">> Bước 2: Đếm số bảng hiện có trong Database PostgreSQL (BODDB)..."
BEFORE_TABLES=$($DOCKER_CMD exec -T db psql -U bookstore_user -d bookstore -t -c "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public';" | tr -d '[:space:]')
echo "   Số bảng dữ liệu hiện tại: $BEFORE_TABLES"

echo ""
echo ">> Bước 3: GIẢ LẬP THẢM HỌA - Xóa trắng bảng 'books' trong Database!"
$DOCKER_CMD exec -T db psql -U bookstore_user -d bookstore -c "DROP TABLE IF EXISTS books CASCADE;"
DURING_TABLES=$($DOCKER_CMD exec -T db psql -U bookstore_user -d bookstore -t -c "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public';" | tr -d '[:space:]')
echo "   Số bảng còn lại sau sự cố: $DURING_TABLES (Bảng books đã bị xóa mất!)"

echo ""
echo ">> Bước 4: Tự động khôi phục từ bản Backup mã hóa AES-256 trên TrueNAS/RAID 1..."
LATEST_ENC=$(ls -t /mnt/truenas-storage/boddb_backup_*.sql.enc /mnt/raid1-storage/boddb_backup_*.sql.enc 2>/dev/null | head -n 1)
bash scripts/restore_boddb.sh "$LATEST_ENC"

echo ""
echo ">> Bước 5: Xác minh dữ liệu sau khi khôi phục..."
AFTER_TABLES=$($DOCKER_CMD exec -T db psql -U bookstore_user -d bookstore -t -c "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public';" | tr -d '[:space:]')
echo "   Số bảng dữ liệu sau khôi phục: $AFTER_TABLES"

if [ "$AFTER_TABLES" = "$BEFORE_TABLES" ]; then
    echo "   [THÀNH CÔNG 100%] Dữ liệu đã được phục hồi nguyên vẹn từ bản Backup AES-256!"
else
    echo "   [CẢNH BÁO] Số bảng trước ($BEFORE_TABLES) và sau ($AFTER_TABLES) chưa khớp."
fi
echo "======================================================================"
