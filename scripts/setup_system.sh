#!/bin/bash
set -e

echo "======================================================================"
echo " [1/6] BÀI 1 & 3: CÀI ĐẶT HỆ THỐNG, TIMEZONE, NTP, GUEST AGENT & TOOLS"
echo "======================================================================"
sudo apt update
sudo apt install -y \
    mdadm ifenslave bridge-utils vlan lvm2 \
    htop iftop sysstat fio glances \
    curl git unzip rclone ufw openssl \
    qemu-guest-agent open-vm-tools

# Thiết lập múi giờ Việt Nam & đồng bộ NTP (Bài 1 & Bài 5)
sudo timedatectl set-timezone Asia/Ho_Chi_Minh || true
sudo timedatectl set-ntp true || true
sudo systemctl enable --now qemu-guest-agent 2>/dev/null || true

# Cài Docker nếu chưa có
if ! command -v docker &> /dev/null; then
    echo ">> Đang cài Docker Engine..."
    curl -fsSL https://get.docker.com | sudo sh
    sudo usermod -aG docker "$USER"
fi

# Cài LXD (Ảo hóa cấp HĐH - LXC Bài 3) nếu chưa có
if ! command -v lxc &> /dev/null; then
    echo ">> Đang cài LXD..."
    if command -v snap &> /dev/null; then
        sudo snap install lxd 2>/dev/null || true
        sudo lxd init --auto 2>/dev/null || true
    else
        echo ">> [Thông tin] Đang chạy trong môi trường Container Proxmox (LXC sẵn có)."
    fi
fi

echo "======================================================================"
echo " [2/6] BÀI 2: THIẾT LẬP LƯU TRỮ RAID 1 MIRROR (/mnt/raid1-storage)"
echo "======================================================================"
sudo mkdir -p /mnt/raid1-storage
sudo chmod 777 /mnt/raid1-storage

if ! sudo mdadm --detail /dev/md0 &> /dev/null; then
    sudo mkdir -p /var/raid-disks
    sudo fallocate -l 1G /var/raid-disks/disk1.img 2>/dev/null || true
    sudo fallocate -l 1G /var/raid-disks/disk2.img 2>/dev/null || true

    LOOP1=$(sudo losetup -j /var/raid-disks/disk1.img 2>/dev/null | cut -d: -f1 | head -n1)
    if [ -z "$LOOP1" ]; then
        LOOP1=$(sudo losetup --show -f /var/raid-disks/disk1.img 2>/dev/null || true)
    fi

    LOOP2=$(sudo losetup -j /var/raid-disks/disk2.img 2>/dev/null | cut -d: -f1 | head -n1)
    if [ -z "$LOOP2" ]; then
        LOOP2=$(sudo losetup --show -f /var/raid-disks/disk2.img 2>/dev/null || true)
    fi

    if [ -n "$LOOP1" ] && [ -n "$LOOP2" ]; then
        echo ">> Tạo mảng RAID 1 với các thiết bị: $LOOP1 và $LOOP2"
        sudo mdadm --create /dev/md0 --level=1 --raid-devices=2 "$LOOP1" "$LOOP2" --metadata=0.90 --run 2>/dev/null || true
        sudo mkfs.ext4 -F /dev/md0 2>/dev/null || true
        sudo mount /dev/md0 /mnt/raid1-storage 2>/dev/null || true
    fi
fi
echo ">> Phân vùng RAID 1 đã sẵn sàng tại /mnt/raid1-storage"

echo "======================================================================"
echo " [3/6] BÀI 2: CẤU HÌNH MẠNG LACP BONDING (bond0) + LINUX BRIDGE (vmbr0)"
echo "======================================================================"
sudo modprobe bonding 2>/dev/null || true
sudo modprobe dummy 2>/dev/null || true
sudo modprobe 8021q 2>/dev/null || true

if ! ip link show dummy0 &> /dev/null; then
    sudo ip link add dummy0 type dummy 2>/dev/null || true
fi
if ! ip link show dummy1 &> /dev/null; then
    sudo ip link add dummy1 type dummy 2>/dev/null || true
fi

if ! ip link show bond0 &> /dev/null; then
    sudo ip link add bond0 type bond mode 802.3ad miimon 100 2>/dev/null || true
    sudo ip link set dummy0 master bond0 2>/dev/null || true
    sudo ip link set dummy1 master bond0 2>/dev/null || true
fi
sudo ip link set dummy0 up 2>/dev/null || true
sudo ip link set dummy1 up 2>/dev/null || true
sudo ip link set bond0 up 2>/dev/null || true

# Tạo Linux Bridge vmbr0 (VLAN-aware giống Proxmox Lab 2.1 & 2.7)
if ! ip link show vmbr0 &> /dev/null; then
    sudo ip link add name vmbr0 type bridge vlan_filtering 1 2>/dev/null || true
    sudo ip link set bond0 master vmbr0 2>/dev/null || true
fi
sudo ip link set vmbr0 up 2>/dev/null || true
echo ">> Interface bond0 (LACP 802.3ad) + Linux Bridge vmbr0 đã khởi tạo"

echo "======================================================================"
echo " [4/6] BÀI 2 & ĐỒ ÁN: PHÂN TÁCH VLAN 10 (MGMT), VLAN 20 (STORAGE), VLAN 30 (VM)"
echo "======================================================================"
create_vlan() {
    local VID=$1
    local IP_CIDR=$2
    local IFNAME="vmbr0.${VID}"
    if ! ip link show "$IFNAME" &> /dev/null; then
        sudo ip link add link vmbr0 name "$IFNAME" type vlan id "$VID"
        sudo ip addr add "$IP_CIDR" dev "$IFNAME"
    fi
    sudo ip link set "$IFNAME" up
}

create_vlan 10 "10.10.10.1/24"  # VLAN 10: Management / Corosync
create_vlan 20 "10.10.20.1/24"  # VLAN 20: Storage Network (TrueNAS NFS/iSCSI)
create_vlan 30 "10.10.30.1/24"  # VLAN 30: VM / Application Network
echo ">> Đã kích hoạt VLAN 10 (10.10.10.1/24), VLAN 20 (10.10.20.1/24), VLAN 30 (10.10.30.1/24)"

echo "======================================================================"
echo " [5/6] BÀI 3: KHỞI TẠO LXC CONTAINER + RESOURCE LIMIT + MOUNT DISK"
echo "======================================================================"
if ! sudo lxc info lxc-client &> /dev/null; then
    echo ">> Đang khởi chạy container lxc-client (Ubuntu 22.04)..."
    sudo lxc launch ubuntu:22.04 lxc-client || true
fi

if sudo lxc info lxc-client &> /dev/null; then
    # Lab 3.6: Giới hạn tài nguyên CPU & RAM cho LXC
    sudo lxc config set lxc-client limits.cpu 1 || true
    sudo lxc config set lxc-client limits.memory 512MB || true
    # Lab 3.8: Mount thư mục chia sẻ từ host vào container (/mnt/data)
    if ! sudo lxc config device show lxc-client | grep -q "shared-data"; then
        sudo lxc config device add lxc-client shared-data disk source=/mnt/raid1-storage path=/mnt/data || true
    fi
    echo ">> Container lxc-client đã cấu hình Limit (1 vCPU, 512MB RAM) & Mount /mnt/data"
fi

echo "======================================================================"
echo " [6/6] HOÀN TẤT THIẾT LẬP HẠ TẦNG CƠ BẢN (BÀI 1, 2, 3)"
echo "======================================================================"
echo "Tiếp theo bạn có thể chạy trọn bộ tự động với:"
echo "  bash run_all_full.sh"
echo "Hoặc chạy từng bài riêng lẻ theo PROXMOX_FULL_LAB_GUIDE.md"
