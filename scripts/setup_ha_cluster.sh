#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

systemctl start docker 2>/dev/null || service docker start 2>/dev/null || true

echo "======================================================================"
echo " [BÀI 5] KHỞI CHẠY HẠ TẦNG HIGH AVAILABILITY (HA) & LOAD BALANCING"
echo "======================================================================"

if [ ! -f .env ]; then
    cp .env.example .env
    KEY="$(openssl rand -base64 32)"
    sed -i "s|^APP_KEY=.*|APP_KEY=base64:$KEY|" .env
    sed -i "s|^DB_PASSWORD=.*|DB_PASSWORD=secret123|" .env
fi

if command -v docker &> /dev/null && docker compose version &> /dev/null; then
    DOCKER_CMD="docker compose"
else
    DOCKER_CMD="sudo docker compose"
fi

echo ">> 1. Dừng cụm container đơn lập cũ nếu có..."
$DOCKER_CMD down || true

echo ">> 2. Khởi chạy Cụm HA Đa Tầng (Nginx Load Balancer + Web 1 + Web 2 + DB)..."
$DOCKER_CMD -f compose.ha.yaml up --build -d

echo ">> 3. Chạy migrations qua Web Node 1..."
$DOCKER_CMD -f compose.ha.yaml exec -T web1 php artisan migrate --force

echo ""
echo "======================================================================"
echo " [THÀNH CÔNG] HẠ TẦNG HIGH AVAILABILITY ĐANG HOẠT ĐỘNG!"
echo "======================================================================"
echo " - Nginx Load Balancer: http://localhost:8080 (phân tải luân phiên)"
echo " - Web Instance 1     : Container web1 (chạy nền)"
echo " - Web Instance 2     : Container web2 (chạy nền dự phòng)"
echo " - Database PostgreSQL: Container db (healthy)"
echo ""
echo ">> Để kiểm tra khả năng chịu lỗi (Failover Simulation), hãy chạy:"
echo "   bash scripts/test_ha_failover.sh"
echo "======================================================================"
