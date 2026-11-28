#!/bin/bash
set -e

# ==============================================================================
# BÀI 4: TÍCH HỢP TRUENAS SHARED STORAGE (NFS) CHO BOOKSTORE
# ==============================================================================

echo "======================================================================"
echo " [BÀI 4 - LAB 4.3 & 4.4] CẤU HÌNH LIÊN KẾT TRUENAS SHARED STORAGE (NFS)"
echo "======================================================================"

sudo apt update
sudo apt install -y nfs-common

MOUNT_POINT="/mnt/truenas-storage"
sudo mkdir -p "$MOUNT_POINT"

TRUENAS_IP="${1:-}"
EXPORT_PATH="${2:-/mnt/pool/nfs-share}"

if [ "$TRUENAS_IP" = "--lab" ]; then
    TRUENAS_IP=""
elif [ -z "$TRUENAS_IP" ] && [ -t 0 ]; then
    echo ">> Không nhận thấy IP TrueNAS trong tham số dòng lệnh."
    echo -n ">> Nhập IP TrueNAS Server (hoặc nhấn ENTER để dùng chế độ LAB NFS cục bộ): "
    read -r USER_IP || true
    TRUENAS_IP="$USER_IP"
fi

if [ -n "$TRUENAS_IP" ]; then
    echo ">> Đang kiểm tra kết nối đến TrueNAS ($TRUENAS_IP)..."
    if showmount -e "$TRUENAS_IP" &>/dev/null; then
        echo ">> Các thư mục export trên TrueNAS:"
        showmount -e "$TRUENAS_IP"
    fi

    echo ">> Đang mount NFS từ $TRUENAS_IP:$EXPORT_PATH vào $MOUNT_POINT..."
    if sudo mount -t nfs "$TRUENAS_IP:$EXPORT_PATH" "$MOUNT_POINT" -o rw,soft,timeo=30; then
        echo ">> [Thành công] Đã kết nối TrueNAS Shared Storage tại $MOUNT_POINT"
    else
        echo ">> [Cảnh báo] Chưa thể mount từ TrueNAS thật. Chuyển sang chế độ LAB NFS cục bộ..."
        TRUENAS_IP=""
    fi
fi

if [ -z "$TRUENAS_IP" ]; then
    echo ">> [Chế độ LAB] Đang thiết lập NFS Server ngay trên Ubuntu VM để chạy thực tế..."
    sudo apt install -y nfs-kernel-server
    sudo mkdir -p /srv/nfs/bookstore-shared
    sudo chmod 777 /srv/nfs/bookstore-shared

    if ! grep -q "/srv/nfs/bookstore-shared" /etc/exports; then
        echo "/srv/nfs/bookstore-shared *(rw,sync,no_subtree_check,no_root_squash)" | sudo tee -a /etc/exports
        sudo exportfs -a
        sudo systemctl restart nfs-kernel-server
    fi

    if ! mountpoint -q "$MOUNT_POINT"; then
        sudo mount -t nfs 127.0.0.1:/srv/nfs/bookstore-shared "$MOUNT_POINT"
    fi
    echo ">> [Thành công] Đã khởi tạo và mount NFS Shared Storage tại $MOUNT_POINT (127.0.0.1)"
fi

sudo chmod 777 "$MOUNT_POINT"
echo ">> Kiểm tra trạng thái phân vùng Shared Storage:"
df -h "$MOUNT_POINT"
echo "======================================================================"
echo "Hoàn tất thiết lập Bài 4 (TrueNAS / NFS Shared Storage)!"
echo "======================================================================"
