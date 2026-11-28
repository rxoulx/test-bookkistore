# KỊCH BẢN QUAY VIDEO DEMO ĐỒ ÁN CUỐI KỲ (15 – 20 PHÚT)

Kịch bản được chia khớp **100% theo Rubric chấm điểm (100 điểm)** của giảng viên môn Công nghệ Ảo hóa (Proxmox VE 2026).

---

## PHẦN 1: GIỚI THIỆU & NGHIỆM THU HẠ TẦNG (Phút 00:00 – 03:00) [10đ]
1. Mở Terminal trên máy ảo Ubuntu, giới thiệu đề tài & cấu trúc thư mục dự án (`ls -la`).
2. Chạy lệnh kiểm tra tổng hợp:
   ```bash
   bash scripts/verify_all.sh
   ```
3. Chỉ vào bảng kết quả `[OK]` màu xanh xác nhận đủ cả 6 bài học đang chạy.

---

## PHẦN 2: DEMO MẠNG & LƯU TRỮ (BÀI 2 & BÀI 4) (Phút 03:00 – 07:00) [20đ]
1. **Chứng minh LACP Bonding, Linux Bridge & 3 VLAN:**
   ```bash
   cat /proc/net/bonding/bond0
   ip -br addr show | grep -E "bond0|vmbr0"
   ```
2. **Chứng minh RAID 1 Mirror & ZFS RAID1 + Snapshot:**
   ```bash
   cat /proc/mdstat
   sudo zpool status zfspool
   sudo zfs list -t snapshot
   ```
3. **Chứng minh TrueNAS Shared Storage (NFS + iSCSI + LVM):**
   ```bash
   df -h /mnt/truenas-storage /mnt/truenas-iscsi
   sudo iscsiadm -m session
   sudo lvs
   ```

---

## PHẦN 3: DEMO LXC CONTAINER & ỨNG DỤNG WEB ĐA TẦNG (BÀI 3) (Phút 07:00 – 10:00) [20đ]
1. **Chứng minh LXC Container (có giới hạn CPU/RAM và mount disk):**
   ```bash
   sudo lxc list
   sudo lxc config show lxc-client | grep -E "limits|shared-data"
   ```
2. **Mở trình duyệt truy cập Website Bookstore:**
   - Mở `http://localhost:8080` -> Thao tác thêm/xem sách để chứng minh Database PostgreSQL hoạt động ổn định.
   - Chạy `docker ps` cho thấy mô hình phân tầng: `bookstore-nginx-lb`, `bookstore-web1`, `bookstore-web2`, `bookstore-db`.

---

## PHẦN 4: DEMO HIGH AVAILABILITY (HA FAILOVER) & MONITORING (BÀI 5) (Phút 10:00 – 14:00) [20đ]
1. **Chạy kịch bản giả lập tắt Node Web 1 (Zero Downtime):**
   ```bash
   bash scripts/test_ha_failover.sh
   ```
   - Chỉ rõ trên màn hình: Ban đầu Nginx phân tải luân phiên giữa IP của `web1` và `web2` (`X-Upstream-Server`).
   - Khi `web1` bị dừng đột ngột, dịch vụ vẫn phản hồi `HTTP 200` liên tục qua `web2`.
   - Sau đó `web1` được khôi phục lại vào cụm.
2. **Mở trình duyệt xem hệ thống Giám sát Monitoring:**
   - cAdvisor Telemetry: `http://localhost:8088`
   - Prometheus Metrics: `http://localhost:9090/targets` (chỉ 3 target `UP`)
   - Grafana Dashboard: `http://localhost:3000` (đăng nhập `admin` / `admin`, xem Data Source Prometheus đã tự kết nối sẵn).

---

## PHẦN 5: DEMO BẢO MẬT, BACKUP 3-2-1 AES-256 & DISASTER RECOVERY (BÀI 6) (Phút 14:00 – 18:00) [20đ]
1. **Chứng minh Firewall 3 lớp & Cron Backup tự động:**
   ```bash
   sudo ufw status numbered
   crontab -l
   ```
   *(Nhấn mạnh: Cổng 5432 của PostgreSQL hoàn toàn không mở ra ngoài).*
2. **Chạy diễn tập Khôi phục Thảm họa (Disaster Recovery Simulation):**
   ```bash
   bash scripts/test_disaster_recovery.sh
   ```
   - Trình bày trực tiếp: Hệ thống tạo backup mã hóa `.sql.enc` (AES-256) đẩy sang RAID 1 + TrueNAS + ZFS Snapshot $\rightarrow$ Giả lập xóa trắng bảng `books` $\rightarrow$ Tự động giải mã và khôi phục nguyên vẹn 100% dữ liệu!
3. F5 lại trang web `http://localhost:8080` để chứng minh dữ liệu sách vẫn nguyên vẹn.

---

## PHẦN 6: KẾT LUẬN, DEVOPS CI/CD & XUẤT HỒ SƠ BÁO CÁO (Phút 18:00 – 20:00) [10đ]
1. **Chạy trực tiếp Pipeline CI/CD + Rolling Upgrade không Downtime (Điểm cộng Bonus):**
   ```bash
   bash scripts/run_cicd_pipeline.sh
   ```
2. **Mở trình duyệt xem Endpoint `/health` & Grafana Dashboard dựng sẵn:**
   - Truy cập `http://localhost:8080/health` (F5 nhiều lần để thấy `web_node` đổi luân phiên giữa `bookstore-web1` và `bookstore-web2`).
   - Vào Grafana `http://localhost:3000` (`admin`/`admin`) $\rightarrow$ Dashboards $\rightarrow$ **Proxmox Private Cloud** $\rightarrow$ **Proxmox 2026 - Bookstore Private Cloud HA Overview** để xem biểu đồ CPU, RAM, Disk, Network & Container trực quan!
3. **Xuất file kết quả thực tế đính kèm báo cáo PDF:**
   ```bash
   bash scripts/generate_final_report_evidence.sh
   ```
   (Kết quả được xuất tự động vào `docs/KET_QUA_NGHIEM_THU_THUC_TE.md`).
4. Kết thúc bài thuyết trình.
