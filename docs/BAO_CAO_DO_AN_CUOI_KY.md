# BÁO CÁO ĐỒ ÁN CUỐI KỲ: CÔNG NGHỆ ẢO HÓA (PROXMOX VE 2026)

**Đề tài:** Xây dựng Private Cloud Mini & Hệ thống Ứng dụng Bookstore Đa tầng có Tính sẵn sàng cao (High Availability), Lưu trữ Tập trung (RAID/ZFS/TrueNAS NFS & iSCSI), Giám sát Prometheus/Grafana và Bảo mật Sao lưu 3-2-1.

- **Sinh viên thực hiện:** `[Điền Họ và Tên]`
- **MSSV:** `[Điền MSSV]`
- **Lớp:** `[Điền Lớp]`
- **Giảng viên hướng dẫn:** `[Điền Tên Giảng Viên]`

---

## 1. TỔNG QUAN & KIẾN TRÚC HỆ THỐNG

### 1.1 Mục tiêu đồ án
Triển khai trọn vẹn 6 nội dung trọng tâm của môn Công nghệ Ảo hóa (Proxmox VE 2026) gắn với hệ thống ứng dụng thực tế **Bookstore (Laravel + PostgreSQL)**:
1. Cài đặt và tối ưu hóa hạ tầng ảo hóa Linux VM / Proxmox VE.
2. Quản trị mạng doanh nghiệp (Linux Bridge `vmbr0`, LACP Bonding `bond0`, phân tách VLAN 10/20/30) và lưu trữ đa tầng (RAID 1 Mirror, RAID 5, ZFS Mirror + Snapshot).
3. Triển khai kết hợp Máy ảo KVM & Container LXC (giới hạn tài nguyên CPU/RAM, mount storage) cùng Web Stack 3 tầng.
4. Tích hợp lưu trữ tập trung **TrueNAS Shared Storage** với cả 2 giao thức **NFS** (File-level) và **iSCSI + LVM** (Block-level), đo kiểm hiệu năng bằng `fio`.
5. Xây dựng hạ tầng **High Availability (HA)** Active-Active (Nginx Load Balancer chia tải 2 Web Nodes `web1` & `web2`), diễn tập Failover không downtime, giám sát thời gian thực với **cAdvisor + Node Exporter + Prometheus + Grafana**.
6. Gia cố bảo mật (**Firewall UFW** Default DENY, SSH Key ED25519, khóa cổng DB nội bộ), chiến lược **Sao lưu 3-2-1 + Mã hóa AES-256**, tự động hóa qua Cron và diễn tập **Disaster Recovery**.

### 1.2 Sơ đồ kiến trúc tổng thể
```text
                         [ Client / Internet ]
                                   │ (Port 8080 - UFW Firewall)
                                   ▼
                   ┌───────────────────────────────┐
                   │   Nginx Load Balancer (DMZ)   │  <-- frontend-net (VLAN 30)
                   └───────┬───────────────┬───────┘
                           │               │
             ┌─────────────▼──┐         ┌──▼─────────────┐
             │  Web Node 1    │  (HA)   │  Web Node 2    │  <-- Laravel PHP-FPM
             │ (bookstore-w1) │◄───────►│ (bookstore-w2) │
             └─────────────┬──┘         └──┬─────────────┘
                           └───────┬───────┘
                                   │ (Port 5432 - Private backend-net)
                                   ▼
                   ┌───────────────────────────────┐
                   │   PostgreSQL Database (BODDB) │
                   └───────────────┬───────────────┘
                                   │ (Backup 3-2-1 + AES-256)
         ┌─────────────────────────┼─────────────────────────┐
         ▼                         ▼                         ▼
 [RAID 1 & ZFS Mirror]    [TrueNAS Shared Storage]    [Cloud Dropbox]
  /mnt/raid1-storage       NFS (/mnt/truenas-storage)  Rclone Offsite
  /mnt/zfs-storage         iSCSI (/mnt/truenas-iscsi)

 [Monitoring Stack]: cAdvisor (8088) + Node Exporter (9100) -> Prometheus (9090) -> Grafana (3000)
 [Virtualization]:   Linux Bridge (vmbr0) + LACP (bond0) + VLAN 10/20/30 + LXC (lxc-client)
```

---

## 2. THIẾT KẾ MẠNG & LƯU TRỮ (BÀI 2 & BÀI 4)

### 2.1 Quy hoạch Mạng & VLAN
| Giao diện / VLAN | Dải mạng | Chức năng |
|---|---|---|
| `bond0` (`dummy0` + `dummy1`) | Mode `802.3ad` (LACP) | Gộp băng thông và dự phòng lỗi card mạng |
| `vmbr0` | Linux Bridge (`vlan_filtering=1`) | Switch ảo lớp 2 hỗ trợ VLAN Trunking |
| `vmbr0.10` (VLAN 10) | `10.10.10.1/24` | Management & Proxmox Corosync Cluster |
| `vmbr0.20` (VLAN 20) | `10.10.20.1/24` | Storage Network (TrueNAS NFS & iSCSI) |
| `vmbr0.30` (VLAN 30) | `10.10.30.1/24` | VM & Application Network |
| `frontend-net` / `backend-net` | Docker Bridge Isolation | Cô lập hoàn toàn Database khỏi mạng đối ngoại |

### 2.2 Quy hoạch Lưu trữ (Storage Design)
| Tầng lưu trữ | Công nghệ | Điểm gắn kết (Mountpoint) | Mục đích |
|---|---|---|---|
| Local Redundancy | `mdadm` RAID 1 Mirror (2 đĩa) | `/mnt/raid1-storage` | Lưu trữ bản backup SQL & AES-256 cục bộ |
| ZFS Enterprise | ZFS Mirror Pool (`zfspool`) | `/mnt/zfs-storage` | Lưu trữ chống lỗi bit-rot & tạo ZFS Snapshot tức thì |
| Shared File Storage | TrueNAS **NFS** | `/mnt/truenas-storage` | Lưu trữ ISO, Backup tập trung cho nhiều Node |
| Shared Block Storage | TrueNAS **iSCSI + LVM** | `/mnt/truenas-iscsi` | Cung cấp Block Disk hiệu năng cao cho VM/Database |

---

## 3. TRIỂN KHAI HIGH AVAILABILITY & MONITORING (BÀI 3 & BÀI 5)

- **LXC Container:** Khởi tạo `lxc-client` chạy Ubuntu 22.04 với giới hạn `1 vCPU`, `512MB RAM` và mount dữ liệu chia sẻ vào `/mnt/data`.
- **Application HA:** Cấu hình `nginx/ha.conf` với `upstream backend_web` (`max_fails=2 fail_timeout=5s`) cân bằng tải luân phiên giữa `bookstore-web1` và `bookstore-web2`, xuất header `X-Upstream-Server` để chứng minh chuyển mạch.
- **Giám sát (Monitoring):** Tích hợp `cAdvisor` (8088), `Node Exporter` (9100), `Prometheus` (9090) và `Grafana` (3000) tự động liên kết datasource.

---

## 4. BẢO MẬT, SAO LƯU 3-2-1 & KHÔI PHỤC THẢM HỌA (BÀI 6)

- **Firewall (UFW):** Chặn toàn bộ kết nối đến (`default deny incoming`), chỉ mở các cổng dịch vụ thiết yếu (`22, 80, 443, 8080, 8088, 3000, 9090, 8006, 5405, 2049, 3260`). Cổng Database `5432` hoàn toàn bị khóa từ bên ngoài.
- **SSH Hardening:** Khởi tạo khóa `ED25519` (`~/.ssh/id_ed25519`), khuyến nghị tắt đăng nhập bằng mật khẩu.
- **Backup 3-2-1 + Mã hóa AES-256:** Tự động chạy qua Cron lúc `02:00` mỗi ngày (`scripts/backup_boddb.sh`), mã hóa bằng `openssl aes-256-cbc -pbkdf2`, đồng bộ ra RAID 1, ZFS Snapshot, TrueNAS NFS và Cloud Dropbox.

---

## 5. KẾT QUẢ KIỂM THỬ & NGHIỆM THU

| Kịch bản kiểm thử | Lệnh thực thi | Kết quả kỳ vọng |
|---|---|---|
| Kiểm tra tổng thể 6 bài | `bash scripts/verify_all.sh` | Tất cả các hạng mục đạt `[OK]` |
| Kiểm thử HA Failover | `bash scripts/test_ha_failover.sh` | Tắt `web1`, HTTP 8080 vẫn trả về `200`, chuyển sang `web2` |
| Diễn tập Disaster Recovery | `bash scripts/test_disaster_recovery.sh` | Xóa bảng `books`, tự giải mã `.sql.enc` và khôi phục 100% |
| Đo tốc độ ổ đĩa iSCSI | `sudo bash scripts/setup_iscsi_storage.sh` | Hiển thị chỉ số Read/Write IOPS từ `fio` |
| CI/CD Pipeline (Bonus) | `.github/workflows/ci-cd.yml` | Tự động kiểm tra cú pháp bash, YAML và build Docker image |
