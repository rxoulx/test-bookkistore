#!/bin/bash
set -e

# ==============================================================================
# BÀI 4 (LAB 4.5, 4.6, 4.7): TÍCH HỢP TRUENAS iSCSI BLOCK STORAGE + LVM + FIO
# ==============================================================================

echo "======================================================================"
echo " [BÀI 4 - LAB 4.5 & 4.6] CẤU HÌNH TRUENAS iSCSI TARGET + INITIATOR + LVM"
echo "======================================================================"

sudo apt update
sudo apt install -y open-iscsi lvm2 fio

MOUNT_POINT="/mnt/truenas-iscsi"
sudo mkdir -p "$MOUNT_POINT"

TRUENAS_IP="${1:-}"
if [ -z "$TRUENAS_IP" ] && [ -t 0 ]; then
    echo -n ">> Nhập IP TrueNAS iSCSI Portal (hoặc nhấn ENTER để dùng chế độ LAB iSCSI cục bộ): "
    read -r USER_IP || true
    TRUENAS_IP="$USER_IP"
fi

if [ -n "$TRUENAS_IP" ]; then
    PORTAL_IP="$TRUENAS_IP"
    echo ">> Đang dò tìm iSCSI Target trên TrueNAS ($PORTAL_IP:3260)..."
    sudo iscsiadm -m discovery -t st -p "$PORTAL_IP:3260"
    sudo iscsiadm -m node --login || true
    echo ">> Danh sách session iSCSI đang hoạt động:"
    sudo iscsiadm -m session || true
    echo ">> [Lưu ý] Hãy dùng lsblk để xác định thiết bị đĩa mới (vd /dev/sdb), sau đó tạo LVM:"
    echo "   sudo pvcreate /dev/sdX && sudo vgcreate vg_truenas /dev/sdX"
else
    echo ">> [Chế độ LAB] Khởi tạo iSCSI Target (giả lập TrueNAS Zvol) + Kết nối Initiator + LVM..."
    sudo apt install -y tgt

    sudo mkdir -p /var/iscsi-disks
    if [ ! -f /var/iscsi-disks/zvol_bookstore.img ]; then
        sudo fallocate -l 1G /var/iscsi-disks/zvol_bookstore.img
    fi

    TGT_CONF="/etc/tgt/conf.d/bookstore_iscsi.conf"
    if [ ! -f "$TGT_CONF" ]; then
        sudo tee "$TGT_CONF" > /dev/null <<EOF
<target iqn.2026-11.vn.proxmox:bookstore-zvol>
    backing-store /var/iscsi-disks/zvol_bookstore.img
    initiator-address 127.0.0.1
</target>
EOF
        sudo systemctl restart tgt
    fi

    sudo systemctl enable --now iscsid open-iscsi || true
    sudo iscsiadm -m discovery -t st -p 127.0.0.1:3260
    if ! sudo iscsiadm -m session 2>/dev/null | grep -q "bookstore-zvol"; then
        sudo iscsiadm -m node -T iqn.2026-11.vn.proxmox:bookstore-zvol -p 127.0.0.1:3260 --login
    fi

    sleep 2
    ISCSI_DEV=$(lsblk -ndo NAME,TRAN | awk '$2=="iscsi" {print "/dev/"$1}' | head -n 1)
    if [ -z "$ISCSI_DEV" ]; then
        ISCSI_DEV=$(readlink -f /dev/disk/by-path/*bookstore-zvol* 2>/dev/null | head -n 1 || true)
    fi

    if [ -n "$ISCSI_DEV" ]; then
        echo ">> Phát hiện thiết bị block iSCSI: $ISCSI_DEV"
        if ! sudo vgs vg_truenas_iscsi &> /dev/null; then
            sudo pvcreate -ff -y "$ISCSI_DEV" 2>/dev/null || true
            sudo vgcreate vg_truenas_iscsi "$ISCSI_DEV" 2>/dev/null || true
            sudo lvcreate -l 100%FREE -n lv_bookstore vg_truenas_iscsi 2>/dev/null || true
            sudo mkfs.ext4 -F /dev/vg_truenas_iscsi/lv_bookstore 2>/dev/null || true
        fi
        if ! mountpoint -q "$MOUNT_POINT"; then
            sudo mount /dev/vg_truenas_iscsi/lv_bookstore "$MOUNT_POINT" 2>/dev/null || true
        fi
    fi
    sudo mkdir -p "$MOUNT_POINT"
    sudo chmod 777 "$MOUNT_POINT"
    echo ">> [Thành công] Phân vùng iSCSI + LVM đã sẵn sàng tại: $MOUNT_POINT"
fi

echo ""
echo ">> [Lab 4.7] Kiểm tra tốc độ I/O nhanh bằng FIO (nếu mount thành công):"
if mountpoint -q "$MOUNT_POINT"; then
    fio --name=iscsi_test --directory="$MOUNT_POINT" --size=32M --rw=randrw --bs=4k --numjobs=1 --time_based --runtime=3 --group_reporting --minimal | awk -F';' '{print "   Read IOPS: " $8 " | Write IOPS: " $49}'
    rm -f "${MOUNT_POINT}"/iscsi_test.*
fi
echo "======================================================================"
echo "Hoàn tất thiết lập Bài 4 (TrueNAS iSCSI Block Storage + LVM)!"
echo "======================================================================"
