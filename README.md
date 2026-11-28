# Dockerized Bookstore System (Enterprise Architecture)

Hệ thống ứng dụng Laravel quản lý sách (Bookstore) tích hợp kiến trúc hạ tầng toàn diện: **Docker, Cloud, RAID 1 (Mirror), LACP Bonding, LXC Containers và Cloud Backup (Dropbox)**.

---

## 🏗️ Kiến Trúc Hệ Thống (Ánh xạ 2 Sơ Đồ Công Nghệ)

```text
[ Client / Browser ] 
       │ (Port 8080)
       ▼
 [ Nginx Proxy / DMZ ] (frontend-net)
       │ (Port 9000 FastCGI)
       ▼
 [ Web App - Laravel ] (frontend-net + backend-net)
       │ (Port 5432)
       ▼
 [ DB - PostgreSQL (BODDB) ] (backend-net)
       │
       ├──► Local Storage: Named Volume `pgdata`
       │
       ├──► RAID 1 Storage (/mnt/raid1-storage): Sao lưu định kỳ (Mirror 2 ổ đĩa ảo)
       │
       └──► Cloud Storage (Dropbox): Đồng bộ bản sao lưu lên Internet / Cloud
```

### Các thành phần chính:
1. **Lưu trữ RAID 1 (Mirror)**: Mảng 2 ổ đĩa ảo qua `mdadm` mount tại `/mnt/raid1-storage`, đảm bảo an toàn dữ liệu chịu lỗi 1 ổ đĩa.
2. **Docker & Phân vùng mạng (Bridge / DMZ / Private)**:
   - `frontend-net`: Nginx (Proxy đối ngoại đóng vai trò DMZ/Portal) và Web.
   - `backend-net`: Mạng riêng nội bộ (Private) kết nối Web và Database PostgreSQL.
3. **Ảo hóa & Giám sát (Telemetry Transport)**:
   - Chạy trên máy ảo Ubuntu (VMware ESXi / Workstation).
   - Container **cAdvisor** (Port 8088) giám sát thời gian thực CPU, RAM, Telemetry mạng.
4. **Kiến trúc Mạng LACP & LXC**:
   - Giao tiếp mạng **LACP / Teaming (`bond0`)** gộp 2 interface tăng băng thông và dự phòng.
   - Hệ thống ảo hóa cấp HĐH **LXC Container** (`lxc-client`) chạy song song trên host.
5. **Đồng bộ Cloud (Dropbox)**:
   - Sử dụng `rclone` đồng bộ tự động dữ liệu từ RAID 1 lên Dropbox theo tiêu chuẩn sao lưu 3-2-1.

---

## 🚀 Hướng Dẫn Chạy Nhanh Trên Ubuntu VM (VMware / Proxmox)

Sau khi copy dự án vào máy ảo Ubuntu:

```bash
cd test-bookkistore-main
```

### ⚡ Cách nhanh nhất (Khuyến nghị): Chạy trọn bộ 1 lệnh duy nhất FULL 6 Bài Proxmox
```bash
bash run_all_full.sh
```
Lệnh này tự động triển khai đầy đủ từ Bài 1 đến Bài 6: **RAID 1, ZFS Mirror + Snapshot, LACP `bond0`, Linux Bridge `vmbr0`, VLAN 10/20/30, LXC (Limit + Mount), TrueNAS NFS + iSCSI/LVM, Cụm HA 2 Web Nodes + Nginx Load Balancer, Monitoring (cAdvisor + Node Exporter + Prometheus + Grafana), Firewall UFW, SSH Key, Cron Auto-Backup và Backup 3-2-1 AES-256**.

- **Website Bookstore (Nginx HA LB)**: `http://localhost:8080`
- **cAdvisor Telemetry**: `http://localhost:8088`
- **Prometheus Metrics**: `http://localhost:9090`
- **Grafana Dashboard (`admin` / `admin`)**: `http://localhost:3000`
- **Báo cáo Đồ án Cuối kỳ & Kịch bản Video Demo**: Xem trong thư mục `docs/` và `PROXMOX_FULL_LAB_GUIDE.md`.

### Hoặc chạy từng bước riêng lẻ:
1. **Cài đặt hạ tầng nền (Bài 1, 2, 3):** `sudo bash scripts/setup_system.sh`
2. **Tạo ZFS Mirror + Snapshot (Bài 2 - Lab 2.8):** `sudo bash scripts/setup_zfs_storage.sh`
3. **Liên kết TrueNAS NFS & iSCSI + LVM (Bài 4):** `bash scripts/setup_truenas_storage.sh` và `sudo bash scripts/setup_iscsi_storage.sh`
4. **Khởi chạy Cụm HA & Monitoring (Bài 5):** `bash scripts/setup_ha_cluster.sh`
5. **Bật Firewall UFW, SSH Key & Cron Backup (Bài 6):** `sudo bash scripts/setup_security_firewall.sh`
6. **Diễn tập HA Failover & Disaster Recovery:** `bash scripts/test_ha_failover.sh` và `bash scripts/test_disaster_recovery.sh`
7. **Nghiệm thu toàn diện 6 bài học:** `bash scripts/verify_all.sh`
8. **(Tùy chọn) Demo RAID 5:** `sudo bash scripts/setup_raid5.sh`

---

## 💾 Sao Lưu & Phục Hồi Dữ Liệu (BODDB & Dropbox)

### Cấu hình kết nối Dropbox (Tùy chọn)
Chạy script liên kết tài khoản Dropbox:
```bash
bash scripts/setup_dropbox.sh
```

### Sao lưu Database (BODDB ➔ RAID 1 ➔ Dropbox)
Chạy lệnh sau để xuất dump database ra phân vùng RAID 1 và đồng bộ lên Dropbox:
```bash
bash scripts/backup_boddb.sh
```

### Khôi phục Database từ bản sao lưu
```bash
# Khôi phục từ bản backup mới nhất trong RAID 1
bash scripts/restore_boddb.sh

# Hoặc chỉ định cụ thể file backup
bash scripts/restore_boddb.sh /mnt/raid1-storage/boddb_backup_20261107_120000.sql
```

---

## 🔍 Bảng Lệnh Kiểm Tra Hệ Thống (Verification)

| Thành phần | Lệnh kiểm tra |
|---|---|
| **Các Docker Containers** | `sudo docker compose ps` |
| **Mảng RAID 1 Mirror** | `cat /proc/mdstat` hoặc `sudo mdadm --detail /dev/md0` |
| **Giao diện LACP (bond0)** | `cat /proc/net/bonding/bond0` |
| **Container LXC** | `sudo lxc list` |
| **Thư mục backup RAID 1** | `ls -lh /mnt/raid1-storage/` |
| **Kiểm tra file trên Dropbox** | `rclone ls dropbox:Bookstore_Backup` |
| **Giám sát Telemetry** | Truy cập `http://localhost:8088` |
