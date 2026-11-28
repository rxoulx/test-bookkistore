#!/bin/bash
set -e

# ==============================================================================
# BÀI 6 (LAB 6.1, 6.2, 6.5, 6.6, 6.11, 6.14):
# FIREWALL 3 LỚP + SSH KEY HARDENING + CRON AUTO BACKUP
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "======================================================================"
echo " [BÀI 6] THIẾT LẬP BẢO MẬT FIREWALL (UFW), SSH KEY & CRON AUTO BACKUP"
echo "======================================================================"

echo ">> 1. Cấu hình Firewall (Default DENY Incoming - Chỉ mở cổng cần thiết)..."
sudo apt update
sudo apt install -y ufw

# Mở SSH trước tiên để đảm bảo không bao giờ bị mất kết nối quản trị
sudo ufw default deny incoming
sudo ufw default allow outgoing

# Security Group: Management & Cluster (Proxmox 8006, SSH 22, Corosync 5405)
sudo ufw allow 22/tcp comment 'SSH Management'
sudo ufw allow 8006/tcp comment 'Proxmox Web GUI'
sudo ufw allow 5405/udp comment 'Proxmox Corosync Cluster'

# Security Group: Web & Portal (HTTP/HTTPS/Bookstore)
sudo ufw allow 80/tcp comment 'HTTP'
sudo ufw allow 443/tcp comment 'HTTPS'
sudo ufw allow 8080/tcp comment 'Bookstore Nginx Load Balancer'

# Security Group: Monitoring (cAdvisor, Grafana, Prometheus)
sudo ufw allow 8088/tcp comment 'cAdvisor Telemetry'
sudo ufw allow 3000/tcp comment 'Grafana Dashboard'
sudo ufw allow 9090/tcp comment 'Prometheus Metrics'

# Security Group: Shared Storage (NFS & iSCSI)
sudo ufw allow 2049/tcp comment 'TrueNAS NFS'
sudo ufw allow 3260/tcp comment 'TrueNAS iSCSI'

# Chú ý: Cổng Database PostgreSQL (5432) KHÔNG được mở ra ngoài (chỉ nằm trong backend-net)
sudo ufw --force enable 2>/dev/null || true
sudo ufw status numbered 2>/dev/null || true

echo ""
echo ">> 2. [Lab 6.14] Khởi tạo khóa SSH Key (ED25519) cho Security Hardening..."
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
if [ ! -f "$HOME/.ssh/id_ed25519" ]; then
    ssh-keygen -t ed25519 -f "$HOME/.ssh/id_ed25519" -N "" -C "proxmox-bookstore-admin"
    echo ">> Đã tạo cặp khóa SSH tại $HOME/.ssh/id_ed25519"
else
    echo ">> Cặp khóa SSH đã tồn tại tại $HOME/.ssh/id_ed25519"
fi
echo "   [Khuyến nghị Production] Để tắt đăng nhập mật khẩu SSH: đặt 'PasswordAuthentication no' trong /etc/ssh/sshd_config"

echo ""
echo ">> 3. [Lab 6.6, 6.11 & Đồ án Cuối Kỳ Phần 6] Lập lịch Backup Policy đa tầng:"
echo "      - Database (BODDB) : Hourly (0 * * * *) -> TrueNAS NFS + RAID 1 + AES-256"
echo "      - Web & Application: Daily  (0 2 * * *) -> TrueNAS NFS + RAID 1 + AES-256"
CRON_DB="0 * * * * /bin/bash ${ROOT_DIR}/scripts/backup_boddb.sh >> /var/log/bookstore_db_hourly.log 2>&1"
CRON_WEB="0 2 * * * /bin/bash ${ROOT_DIR}/scripts/backup_webapp_daily.sh >> /var/log/bookstore_webapp_daily.log 2>&1"
(crontab -l 2>/dev/null | grep -v "backup_boddb.sh" | grep -v "backup_webapp_daily.sh"; echo "$CRON_DB"; echo "$CRON_WEB") | crontab -
echo ">> Danh sách lịch Cron Backup Policy hiện tại:"
crontab -l | grep -E "backup_boddb|backup_webapp_daily"

echo "======================================================================"
echo "Hoàn tất thiết lập Bảo mật & Tự động hóa Bài 6!"
echo "======================================================================"
