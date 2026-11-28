#!/bin/bash
set -e

# ==============================================================================
# MASTER SCRIPT: TRIỂN KHAI FULL 100% GIÁO TRÌNH PROXMOX 2026 + ĐỒ ÁN CUỐI KỲ
# Chạy ổn định 1 lệnh duy nhất trên máy ảo Ubuntu Linux (VMware / Proxmox)
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "======================================================================"
echo "  BẮT ĐẦU TRIỂN KHAI FULL: 6 BÀI PROXMOX 2026 + ĐỒ ÁN CUỐI KỲ (100đ)"
echo "======================================================================"

echo ""
echo ">>> [1/9] Cài đặt Nền tảng, RAID 1, Bonding, Bridge vmbr0, VLAN 10/20/30, LXC..."
sudo bash scripts/setup_system.sh

echo ""
echo ">>> [2/9] Cài đặt ZFS RAID1 Mirror Pool & ZFS Snapshot (Bài 2 - Lab 2.8)..."
sudo bash scripts/setup_zfs_storage.sh

echo ""
echo ">>> [3/9] Cài đặt Shared Storage NFS (Bài 4 & Đồ án Phần 2-3)..."
bash scripts/setup_truenas_storage.sh --lab

echo ""
echo ">>> [4/9] Cài đặt Shared Storage iSCSI + LVM + FIO Benchmark (Bài 4)..."
sudo bash scripts/setup_iscsi_storage.sh < /dev/null

echo ""
echo ">>> [5/9] Khởi chạy Cụm HA 2 Web Nodes + Nginx LB + Prometheus & Grafana..."
bash scripts/setup_ha_cluster.sh

echo ""
echo ">>> [6/9] Thiết lập Firewall UFW + SSH Key + Backup Policy (DB Hourly / Web Daily)..."
sudo bash scripts/setup_security_firewall.sh

echo ""
echo ">>> [7/9] Thực hiện Sao lưu 3-2-1 Mã hóa AES-256 (Database + Web/App Daily)..."
bash scripts/backup_boddb.sh
bash scripts/backup_webapp_daily.sh

echo ""
echo ">>> [8/9] Tự động xuất Hồ sơ Minh chứng Thực tế cho Báo cáo PDF..."
bash scripts/generate_final_report_evidence.sh

echo ""
echo ">>> [9/9] Chạy Kiểm tra Nghiệm thu Toàn diện (Verify All)..."
bash scripts/verify_all.sh

echo ""
echo "======================================================================"
echo "  TRIỂN KHAI THÀNH CÔNG 100%! CÁC DỊCH VỤ ĐANG HOẠT ĐỘNG:"
echo "======================================================================"
echo "  - Website Bookstore (Nginx HA LB) : http://localhost:8080"
echo "  - Live HA Health JSON Endpoint    : http://localhost:8080/health"
echo "  - cAdvisor Telemetry              : http://localhost:8088"
echo "  - Prometheus Metrics              : http://localhost:9090"
echo "  - Grafana Dashboard (admin/admin) : http://localhost:3000"
echo "    (Dashboard dựng sẵn: Proxmox Private Cloud -> Bookstore HA Overview)"
echo ""
echo "  Các bài diễn tập Demo lấy điểm tối đa (100/100 Rubric):"
echo "  1. Demo HA Failover (tắt Web1)    : bash scripts/test_ha_failover.sh"
echo "  2. Demo Disaster Recovery (DB)    : bash scripts/test_disaster_recovery.sh"
echo "  3. Demo CI/CD Rolling Deploy      : bash scripts/run_cicd_pipeline.sh"
echo "  4. Demo Cloud Dropbox (tùy chọn)  : bash scripts/setup_dropbox.sh"
echo "  5. Hồ sơ báo cáo thực tế đã tạo   : docs/KET_QUA_NGHIEM_THU_THUC_TE.md"
echo "======================================================================"
