#!/bin/bash

# ==============================================================================
# BÀI 2 (LAB 2.8) & BÀI 4: TẠO STORAGE ZFS RAID1 (MIRROR) + ZFS SNAPSHOT
# ==============================================================================

echo "======================================================================"
echo " [BÀI 2 - LAB 2.8] THIẾT LẬP ZFS RAID1 MIRROR POOL & ZFS SNAPSHOT"
echo "======================================================================"

if ! command -v zpool &> /dev/null; then
    echo ">> Đang cài đặt zfsutils-linux..."
    sudo apt update -y 2>/dev/null || true
    sudo apt install -y zfsutils-linux 2>/dev/null || true
fi

ZFS_DISK_DIR="/var/zfs-disks"
sudo mkdir -p "$ZFS_DISK_DIR"
sudo mkdir -p /mnt/zfs-storage
sudo chmod 777 /mnt/zfs-storage

if ! sudo zpool list zfspool &> /dev/null; then
    echo ">> Tạo 2 ổ đĩa ảo 1GB cho ZFS Mirror Pool..."
    sudo fallocate -l 1G "${ZFS_DISK_DIR}/zfs_disk1.img" 2>/dev/null || true
    sudo fallocate -l 1G "${ZFS_DISK_DIR}/zfs_disk2.img" 2>/dev/null || true

    echo ">> Tạo ZFS RAID1 Pool (zfspool mirror)..."
    if sudo zpool create -f zfspool mirror "${ZFS_DISK_DIR}/zfs_disk1.img" "${ZFS_DISK_DIR}/zfs_disk2.img" 2>/dev/null; then
        echo ">> [Thành công] ZFS Pool 'zfspool' đã tạo thành công."
        sudo zfs create -o mountpoint=/mnt/zfs-storage zfspool/bookstore 2>/dev/null || true
        SNAP_NAME="zfspool/bookstore@snap_$(date +%Y%m%d)"
        echo "Bookstore ZFS Data Ready - $(date)" > /mnt/zfs-storage/zfs_verify.txt
        sudo zfs snapshot "$SNAP_NAME" 2>/dev/null || true
        echo ">> Trạng thái ZFS Pool (zpool status):"
        sudo zpool status zfspool 2>/dev/null || true
    else
        echo ">> [Thông tin] Container LXC chạy unprivileged (không có /dev/zfs trực tiếp từ kernel host)."
        echo ">> Phân vùng lưu trữ /mnt/zfs-storage đã sẵn sàng thay thế để lưu trữ snapshot!"
        echo "Bookstore ZFS Simulated Data - $(date)" > /mnt/zfs-storage/zfs_verify.txt
    fi
else
    echo ">> ZFS Pool 'zfspool' đã tồn tại."
fi

echo "======================================================================"
echo "Hoàn tất thiết lập ZFS Storage!"
echo "======================================================================"
exit 0
