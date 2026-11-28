#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

if command -v docker &> /dev/null && docker compose version &> /dev/null; then
    DOCKER_CMD="docker compose"
else
    DOCKER_CMD="sudo docker compose"
fi

echo "======================================================================"
echo " [BÀI 5] THỬ NGHIỆM KHẢ NĂNG CHỊU LỖI & CHUYỂN VÙNG TỰ ĐỘNG (HA FAILOVER)"
echo "======================================================================"

echo ">> 1. Kiểm tra cân bằng tải (Round-Robin giữa bookstore-web1 & bookstore-web2):"
for i in 1 2 3 4; do
    UPSTREAM=$(curl -sI http://localhost:8080/health | grep -i "X-Upstream-Server" | tr -d '\r')
    BODY=$(curl -s http://localhost:8080/health || echo "{}")
    echo "   Request #$i -> $UPSTREAM | $BODY"
done

echo ""
echo ">> 2. GIẢ LẬP SỰ CỐ: Tắt cưỡng bức Web Node 1 (Simulate Node Crash)..."
$DOCKER_CMD -f compose.ha.yaml stop web1

echo ">> 3. Kiểm tra truy cập ngay sau sự cố (Zero Downtime Test):"
for i in 1 2; do
    UPSTREAM=$(curl -sI http://localhost:8080/health | grep -i "X-Upstream-Server" | tr -d '\r')
    HTTP_AFTER_CRASH=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/health || echo "000")
    BODY=$(curl -s http://localhost:8080/health || echo "{}")
    echo "   Failover Request #$i -> HTTP $HTTP_AFTER_CRASH | $UPSTREAM | $BODY"
done

if [ "$HTTP_AFTER_CRASH" = "200" ] || [ "$HTTP_AFTER_CRASH" = "302" ]; then
    echo "   [THÀNH CÔNG] Dịch vụ vẫn hoạt động bình thường! (HTTP $HTTP_AFTER_CRASH)"
    echo "   >> Nginx Load Balancer đã tự động phát hiện lỗi và chuyển hướng (Failover) sang Web Node 2."
else
    echo "   [CẢNH BÁO] Phản hồi HTTP: $HTTP_AFTER_CRASH"
fi

echo ""
echo ">> 4. Khôi phục lại Web Node 1 về cụm..."
$DOCKER_CMD -f compose.ha.yaml start web1
echo ">> Cả 2 Web Nodes đã quay lại trạng thái High Availability sẵn sàng cân bằng tải."
echo "======================================================================"
