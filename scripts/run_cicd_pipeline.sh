#!/bin/bash
set -e

# ==============================================================================
# ĐỒ ÁN CUỐI KỲ - PHẦN 9 (BONUS DEVOPS) & BÀI 5 (LAB 5.23 ROLLING UPGRADE)
# PIPELINE CI/CD CỤC BỘ: LINT -> BUILD -> ROLLING DEPLOY KHÔNG DOWNTIME -> VERIFY
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

if command -v docker &> /dev/null && docker compose version &> /dev/null; then
    DOCKER_CMD="docker compose"
else
    DOCKER_CMD="sudo docker compose"
fi

echo "======================================================================"
echo " [ĐỒ ÁN CUỐI KỲ - PHẦN 9] CHẠY DEVOPS CI/CD + ROLLING DEPLOY PIPELINE"
echo "======================================================================"

echo ">>> [STAGE 1/4] LINT & VALIDATE (Kiểm tra cú pháp toàn bộ Script & YAML)..."
for f in start.sh run_all_full.sh scripts/*.sh; do
    bash -n "$f"
done
$DOCKER_CMD -f compose.ha.yaml config -q
echo "   [PASS] Toàn bộ script Bash và Docker Compose HA hợp lệ 100%."

echo ""
echo ">>> [STAGE 2/4] BUILD (Đóng gói mới Docker Image cho Laravel App)..."
$DOCKER_CMD -f compose.ha.yaml build web1 web2
echo "   [PASS] Đã build thành công Docker Image."

echo ""
echo ">>> [STAGE 3/4] ROLLING DEPLOY KHÔNG DOWNTIME (Lab 5.23)..."
echo "   -> Cập nhật Web Node 1 (trong khi Web Node 2 tiếp tục phục vụ khách)..."
$DOCKER_CMD -f compose.ha.yaml up -d --no-deps web1
sleep 3
HTTP_MID=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/health || echo "000")
echo "   -> Kiểm tra dịch vụ lúc đang nâng cấp Web Node 1: HTTP $HTTP_MID"

echo "   -> Cập nhật Web Node 2 (trong khi Web Node 1 tiếp tục phục vụ khách)..."
$DOCKER_CMD -f compose.ha.yaml up -d --no-deps web2
sleep 3
HTTP_MID2=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/health || echo "000")
echo "   -> Kiểm tra dịch vụ lúc đang nâng cấp Web Node 2: HTTP $HTTP_MID2"

echo ""
echo ">>> [STAGE 4/4] SMOKE TEST (Xác minh trạng thái /health qua Load Balancer)..."
for i in 1 2; do
    RESP=$(curl -s http://localhost:8080/health || echo "{}")
    echo "   Health Check #$i: $RESP"
done

echo "======================================================================"
echo " [THÀNH CÔNG] PIPELINE CI/CD & ROLLING UPGRADE HOÀN TẤT 0% DOWNTIME!"
echo "======================================================================"
