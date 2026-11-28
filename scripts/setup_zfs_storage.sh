#!/bin/bash
set -e

# ==============================================================================
# BÀI 2 (LAB 2.8) & BÀI 4: TẠO STORAGE ZFS RAID1 (MIRROR) + ZFS SNAPSHOT
# ==============================================================================

echo "======================================================================"
echo " [BÀI 2 - LAB 2.8] THIẾT LẬP ZFS RAID1 MIRROR POOL & ZFS SNAPSHOT"
echo "======================================================================"

if ! command -v zpool &> /dev/null; then
    echo ">> Đang cài đặt zfsutils-linux..."
    sudo apt update
    sudo apt install -y zfsutils-linux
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
    sudo zpool create -f zfspool mirror "${ZFS_DISK_DIR}/zfs_disk1.img" "${ZFS_DISK_DIR}/zfs_disk2.img" 2>/dev/null || true
else
    echo ">> ZFS Pool 'zfspool' đã tồn tại."
fi

# Tạo Dataset và mount tại /mnt/zfs-storage
if ! sudo zfs list zfspool/bookstore &> /dev/null; then
    sudo zfs create -o mountpoint=/mnt/zfs-storage zfspool/bookstore 2>/dev/null || true
fi

# Tạo Snapshot kiểm chứng (Lab 2.8)
SNAP_NAME="zfspool/bookstore@snap_$(date +%Y%m%d)"
if ! sudo zfs list -t snapshot "$SNAP_NAME" &> /dev/null; then
    echo "Bookstore ZFS Data Ready - $(date)" > /mnt/zfs-storage/zfs_verify.txt
    sudo zfs snapshot "$SNAP_NAME"
    echo ">> [Thành công] Đã tạo ZFS Snapshot: $SNAP_NAME"
fi

echo ""
echo ">> Trạng thái ZFS Pool (zpool status):"
sudo zpool status zfspool

echo ""
echo ">> Danh sách ZFS Snapshots (zfs list -t snapshot):"
sudo zfs list -t snapshot
echo "======================================================================"
echo "Hoàn tất thiết lập ZFS RAID1 Mirror & Snapshot!"
echo "======================================================================"
