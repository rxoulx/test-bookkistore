# HƯỚNG DẪN THỰC THI TOÀN DIỆN: DỰ ÁN BOOKSTORE — FULL 100% GIÁO ÁN PROXMOX VE 2026

Tài liệu này ánh xạ đầy đủ **100% mọi bài học, bài lab và yêu cầu Đồ án cuối kỳ** trong giáo trình **Proxmox 2026** vào dự án `test-bookkistore-main`, chạy ổn định trực tiếp trên máy ảo **Ubuntu Linux (VMware / Proxmox KVM)**.

---

## 🏗️ BẢNG ÁNH XẠ 100% GIÁO ÁN GIẢNG VIÊN (KHÔNG THIẾU BẤT KỲ MỤC NÀO)

| Phần trong Giáo án | Yêu cầu chi tiết từ Notion Giảng viên | Thành phần & Script thực thi trong Dự án |
|---|---|---|
| **Bài 1: Tổng quan & Cài đặt** | Ubuntu VM (KVM/VMware), Timezone `Asia/Ho_Chi_Minh`, NTP Sync, công cụ hệ thống (`htop`, `glances`, `curl`, `git`). | `scripts/setup_system.sh` |
| **Bài 2: Mạng & Lưu trữ** | • Linux Bridge `vmbr0` (VLAN-aware — Lab 2.1, 2.7)<br>• LACP Bonding `bond0` mode `802.3ad` (Lab 2.3, 2.6)<br>• Phân tách 3 VLAN: VLAN 10 (Mgmt), VLAN 20 (Storage), VLAN 30 (VM)<br>• RAID 1 Mirror (`/mnt/raid1-storage`) + RAID 5 (`setup_raid5.sh`)<br>• **ZFS RAID1 Mirror Pool (`zfspool`) + ZFS Snapshot** (Lab 2.8)<br>• Công cụ đo `iftop`, `iostat` (`sysstat`), `htop` (Lab 2.13) | `scripts/setup_system.sh`<br>`scripts/setup_zfs_storage.sh`<br>`scripts/setup_raid5.sh` |
| **Bài 3: KVM & LXC** | • Cài đặt `qemu-guest-agent` (Lab 3.2) & `open-vm-tools`<br>• Container **LXC (`lxc-client`)** + giới hạn CPU/RAM (Lab 3.6) + Mount ổ host `/mnt/data` (Lab 3.8)<br>• **Web Stack 3 tầng** (Nginx $\rightarrow$ Laravel $\rightarrow$ PostgreSQL — Lab 3.9)<br>• Horizontal Scaling + Giám sát cAdvisor (Lab 3.11, 3.12) | `scripts/setup_system.sh`<br>`compose.ha.yaml`<br>`nginx/ha.conf` |
| **Bài 4: TrueNAS Shared Storage** | • **NFS Shared Storage** (`/mnt/truenas-storage` — Lab 4.3, 4.4)<br>• **iSCSI Block Storage + LVM** (`/mnt/truenas-iscsi` — Lab 4.5, 4.6)<br>• Benchmark hiệu năng I/O bằng **`fio`** (Lab 4.7)<br>*(Hỗ trợ cả kết nối TrueNAS thật lẫn chế độ tự dựng NFS/iSCSI Lab tại chỗ)* | `scripts/setup_truenas_storage.sh`<br>`scripts/setup_iscsi_storage.sh` |
| **Bài 5: Cluster & HA** | • **HA Active-Active Cluster:** Nginx Load Balancer chia tải `web1` & `web2` (header `X-Upstream-Server`)<br>• **Diễn tập Failover Zero Downtime:** Tắt `web1`, tự chuyển `web2` (`test_ha_failover.sh`)<br>• **Monitoring Stack:** `cAdvisor` (8088) + `Node Exporter` (9100) + **Prometheus** (9090) + **Grafana** (3000) (Lab 5.21) | `compose.ha.yaml`<br>`scripts/setup_ha_cluster.sh`<br>`scripts/test_ha_failover.sh`<br>`monitoring/` |
| **Bài 6: Bảo mật & Sao lưu** | • **Firewall UFW** (Default DENY incoming, khóa cổng DB 5432, mở cổng theo Security Group — Lab 6.1, 6.2, 6.5)<br>• **SSH Key Hardening** (`ED25519` — Lab 6.14)<br>• **Cron Auto-Backup** 02:00 hằng ngày (Lab 6.6, 6.11)<br>• **Backup 3-2-1 + Mã hóa AES-256 (`.sql.enc`)** ra RAID 1, ZFS Snapshot, TrueNAS NFS & Cloud Dropbox (Lab 6.9, 6.10)<br>• **Diễn tập Disaster Recovery Simulation** (Lab 6.15) | `scripts/setup_security_firewall.sh`<br>`scripts/backup_boddb.sh`<br>`scripts/restore_boddb.sh`<br>`scripts/test_disaster_recovery.sh`<br>`scripts/setup_dropbox.sh` |
| **Đồ án Cuối Kỳ (100đ)** | • Mẫu **Báo cáo PDF** đầy đủ kiến trúc & kết quả kiểm thử<br>• **Kịch bản quay Video Demo 15–20 phút** khớp từng mục Rubric<br>• **Bonus DevOps:** CI/CD Pipeline tự động kiểm tra & build Docker Image | `docs/BAO_CAO_DO_AN_CUOI_KY.md`<br>`docs/KICH_BAN_DEMO_VIDEO.md`<br>`.github/workflows/ci-cd.yml` |

---

## 🚀 CHẠY TRỌN BỘ 1 LỆNH DUY NHẤT TRÊN UBUNTU (VMWARE)

Sau khi copy thư mục `test-bookkistore-main` vào máy ảo Ubuntu, mở Terminal và chạy đúng 1 lệnh:

```bash
bash run_all_full.sh
```

Hệ thống sẽ tự động chạy toàn bộ 8 bước từ Bài 1 đến Bài 6 và in bảng nghiệm thu `verify_all.sh`!

### Các dịch vụ sau khi khởi chạy xong:
- **Website Bookstore (Nginx HA Load Balancer):** `http://localhost:8080`
- **cAdvisor Telemetry:** `http://localhost:8088`
- **Prometheus Metrics:** `http://localhost:9090`
- **Grafana Dashboard:** `http://localhost:3000` *(User: `admin` / Pass: `admin`)*

### Các lệnh diễn tập Demo lấy điểm tối đa:
```bash
# 1. Diễn tập HA Failover (tắt Web Node 1, dịch vụ vẫn chạy qua Web Node 2)
bash scripts/test_ha_failover.sh

# 2. Diễn tập Disaster Recovery (xóa bảng DB, tự giải mã AES-256 & phục hồi 100%)
bash scripts/test_disaster_recovery.sh

# 3. Kiểm tra lại toàn bộ 6 bài học
bash scripts/verify_all.sh
```
