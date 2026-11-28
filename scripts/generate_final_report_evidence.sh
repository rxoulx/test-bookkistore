#!/bin/bash

# ==============================================================================
# ĐỒ ÁN CUỐI KỲ: TỰ ĐỘNG XUẤT HỒ SƠ MINH CHỨNG NGHIỆM THU THỰC TẾ
# Tạo file docs/KET_QUA_NGHIEM_THU_THUC_TE.md để chèn trực tiếp vào Báo cáo PDF
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

OUT_FILE="docs/KET_QUA_NGHIEM_THU_THUC_TE.md"
mkdir -p docs

{
    echo "# KẾT QUẢ NGHIỆM THU THỰC TẾ HỆ THỐNG (PROXMOX 2026)"
    echo ""
    echo "- **Thời điểm thu thập:** $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "- **Hostname:** $(hostname)"
    echo "- **Hệ điều hành:** $(grep PRETTY_NAME /etc/os-release 2>/dev/null | cut -d= -f2 | tr -d '\"')"
    echo ""
    echo "## 1. Bảng Nghiệm Thu Tổng Hợp (verify_all.sh)"
    echo '```text'
    bash scripts/verify_all.sh | sed -r "s/\x1B\[([0-9]{1,3}(;[0-9]{1,2})?)?[mGK]//g"
    echo '```'
    echo ""
    echo "## 2. Hạ tầng Mạng: LACP Bonding, Linux Bridge & VLAN 10/20/30"
    echo '```text'
    ip -br addr show | grep -E "bond0|vmbr0" || true
    echo "--- /proc/net/bonding/bond0 ---"
    head -n 25 /proc/net/bonding/bond0 2>/dev/null || true
    echo '```'
    echo ""
    echo "## 3. Hạ tầng Lưu trữ: RAID 1, ZFS Mirror + Snapshot, TrueNAS NFS & iSCSI"
    echo '```text'
    echo "--- RAID /proc/mdstat ---"
    cat /proc/mdstat 2>/dev/null || true
    echo "--- ZFS Pool & Snapshots ---"
    sudo zpool status zfspool 2>/dev/null || true
    sudo zfs list -t snapshot 2>/dev/null || true
    echo "--- Shared Storage Mounts ---"
    df -h /mnt/raid1-storage /mnt/zfs-storage /mnt/truenas-storage /mnt/truenas-iscsi 2>/dev/null || true
    echo '```'
    echo ""
    echo "## 4. Containers (LXC & Docker HA Multi-tier Stack)"
    echo '```text'
    echo "--- LXC Containers ---"
    sudo lxc list 2>/dev/null || true
    echo "--- Docker Containers ---"
    docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null || true
    echo "--- Live HA Health Check (/health) ---"
    curl -s http://localhost:8080/health 2>/dev/null || true
    echo ""
    curl -s http://localhost:8080/health 2>/dev/null || true
    echo ""
    echo '```'
    echo ""
    echo "## 5. Bảo mật Firewall UFW & Lịch Sao lưu Policy (Hourly DB + Daily Web)"
    echo '```text'
    sudo ufw status numbered 2>/dev/null || true
    echo "--- Cron Backup Policy ---"
    crontab -l 2>/dev/null || true
    echo "--- Danh sách bản Backup AES-256 ---"
    ls -lh /mnt/truenas-storage/ /mnt/raid1-storage/ 2>/dev/null | grep -E "\.enc|\.sql" | tail -n 10 || true
    echo '```'
} > "$OUT_FILE"

echo "======================================================================"
echo " [THÀNH CÔNG] Đã xuất toàn bộ bằng chứng thực tế vào file:"
echo "   $OUT_FILE"
echo " Bạn có thể đính kèm hoặc copy trực tiếp vào Báo cáo PDF nộp giảng viên!"
echo "======================================================================"
