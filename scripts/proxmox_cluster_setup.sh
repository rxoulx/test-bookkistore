#!/bin/bash
set -e

# ==============================================================================
# ĐỒ ÁN CUỐI KỲ (PHẦN 1, 2, 3, 5): SCRIPT TRIỂN KHAI CHUẨN TRÊN PROXMOX VE THẬT
# Dành cho Cụm 3 Node: pve01 (192.168.10.11), pve02 (.12), pve03 (.13) + TrueNAS
# ==============================================================================

usage() {
    echo "Cách sử dụng trên các máy chủ Proxmox VE thật:"
    echo "  1. Trên pve01 (Khởi tạo Cluster)    : bash scripts/proxmox_cluster_setup.sh init"
    echo "  2. Trên pve02/03 (Gia nhập Cluster) : bash scripts/proxmox_cluster_setup.sh join 192.168.10.11"
    echo "  3. Gắn TrueNAS NFS & iSCSI          : bash scripts/proxmox_cluster_setup.sh storage <IP_TRUENAS> /mnt/pool/proxmox-backup <IQN_TARGET>"
    echo "  4. Kích hoạt HA cho VM (vd VM 101)  : bash scripts/proxmox_cluster_setup.sh ha 101"
    echo "  5. Chế độ Bảo trì (Maintenance Mode): bash scripts/proxmox_cluster_setup.sh maintenance enable pve01"
    echo "  6. Kiểm tra trạng thái Cluster & HA : bash scripts/proxmox_cluster_setup.sh status"
}

if ! command -v pvecm &> /dev/null; then
    echo "[Thông tin] Máy này là Ubuntu VM (không phải Proxmox VE Host)."
    echo "Script này cung cấp đầy đủ bộ lệnh chuẩn để chạy trực tiếp khi triển khai trên 3 Node Proxmox thật."
    echo ""
    usage
    exit 0
fi

ACTION="${1:-status}"

case "$ACTION" in
    init)
        CLUSTER_NAME="${2:-private-cloud-cluster}"
        echo ">> [Phần 1] Khởi tạo Proxmox Cluster '$CLUSTER_NAME' trên pve01..."
        pvecm create "$CLUSTER_NAME"
        pvecm status
        ;;
    join)
        MASTER_IP="${2:?Thiếu IP của pve01 (vd: 192.168.10.11)}"
        echo ">> [Phần 1] Gia nhập Node hiện tại vào Cluster tại $MASTER_IP..."
        pvecm add "$MASTER_IP"
        pvecm status
        ;;
    storage)
        NAS_IP="${2:?Thiếu IP TrueNAS}"
        NFS_EXPORT="${3:-/mnt/pool/proxmox-backup}"
        ISCSI_IQN="${4:-iqn.2026-11.vn.proxmox:bookstore-zvol}"
        echo ">> [Phần 2 & 3] Kết nối TrueNAS NFS & iSCSI vào Proxmox Cluster..."
        pvesm add nfs truenas-nfs --server "$NAS_IP" --export "$NFS_EXPORT" --content iso,backup,vztmpl
        pvesm add iscsi truenas-iscsi --portal "$NAS_IP:3260" --target "$ISCSI_IQN" --content none
        pvesm status
        ;;
    ha)
        VMID="${2:?Thiếu VM ID (vd: 101)}"
        echo ">> [Phần 5] Tạo HA Group (pve01 ưu tiên 100, pve02 ưu tiên 50) & kích hoạt HA cho VM $VMID..."
        ha-manager groupadd ha-bookstore -nodes "pve01:100,pve02:50,pve03:10" -nofailback 0 || true
        ha-manager add "vm:${VMID}" --group ha-bookstore --state started --max_restart 2 --max_relocate 2
        ha-manager status
        ;;
    maintenance)
        MODE="${2:?Nhập enable hoặc disable}"
        NODE="${3:?Nhập tên node (vd: pve01)}"
        echo ">> [Lab 5.17] Chuyển Node $NODE sang Maintenance Mode: $MODE..."
        ha-manager crm-command node-maintenance "$MODE" "$NODE"
        ha-manager status
        ;;
    status)
        echo "=== TRẠNG THÁI PROXMOX CLUSTER ==="
        pvecm status
        echo ""
        echo "=== TRẠNG THÁI SHARED STORAGE ==="
        pvesm status
        echo ""
        echo "=== TRẠNG THÁI HIGH AVAILABILITY (HA) ==="
        ha-manager status
        ;;
    *)
        usage
        ;;
esac
