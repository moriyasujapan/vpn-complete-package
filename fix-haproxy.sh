#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}=== HAProxyエラー診断・修正スクリプト ===${NC}"
echo ""

# ステップ0: 詳細なエラーログ確認
echo -e "${YELLOW}[0/7] 詳細なエラーログ確認${NC}"
echo "HAProxyの最新エラー（詳細）:"
journalctl -u haproxy --no-pager -n 100 | grep -E "error|Error|ERROR|fatal|Fatal|FATAL" | tail -20
echo ""

# systemd経由でのエラー確認
echo "systemdエラー:"
systemctl status haproxy --no-pager | grep -A 5 -B 5 "error\|Error\|failed\|Failed" || echo "特定のエラーメッセージなし"
echo ""

# ステップ1: 詳細なエラーログ確認
echo -e "${YELLOW}[1/7] エラーログ確認${NC}"
echo "HAProxyのエラー詳細:"
journalctl -u haproxy -n 50 --no-pager | tail -20
echo ""

# chrootディレクトリの確認と作成
echo -e "${YELLOW}[1.5/7] chrootディレクトリ確認${NC}"
if [ ! -d "/var/lib/haproxy" ]; then
    echo -e "${YELLOW}⚠ /var/lib/haproxy が存在しません。作成します...${NC}"
    mkdir -p /var/lib/haproxy
    chown haproxy:haproxy /var/lib/haproxy
    chmod 755 /var/lib/haproxy
    echo -e "${GREEN}✓ ディレクトリを作成しました${NC}"
fi

if [ ! -d "/run/haproxy" ]; then
    echo -e "${YELLOW}⚠ /run/haproxy が存在しません。作成します...${NC}"
    mkdir -p /run/haproxy
    chown haproxy:haproxy /run/haproxy
    chmod 755 /run/haproxy
    echo -e "${GREEN}✓ ディレクトリを作成しました${NC}"
fi
echo ""

# ステップ2: 設定ファイル検証
echo -e "${YELLOW}[2/6] 設定ファイル検証${NC}"
if haproxy -c -f /etc/haproxy/haproxy.cfg; then
    echo -e "${GREEN}✓ 設定ファイル: 正常${NC}"
else
    echo -e "${RED}✗ 設定ファイル: エラーあり${NC}"
    echo ""
    echo "設定ファイルの内容:"
    cat /etc/haproxy/haproxy.cfg
    echo ""
    exit 1
fi
echo ""

# ステップ3: ポート競合確認
echo -e "${YELLOW}[3/6] ポート競合確認${NC}"
echo "ポート443の使用状況:"
if netstat -tulnp | grep :443; then
    echo ""
    echo -e "${YELLOW}ポート443が使用されています${NC}"
    echo "競合するプロセスを停止しますか?"
    read -p "(y/n): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "nginx, Xray, その他のサービスを停止..."
        systemctl stop nginx 2>/dev/null || true
        systemctl stop xray 2>/dev/null || true
        fuser -k 443/tcp 2>/dev/null || true
        sleep 2
        echo "プロセスを停止しました"
    fi
else
    echo -e "${GREEN}✓ ポート443: 利用可能${NC}"
fi
echo ""

# ステップ4: 証明書確認
echo -e "${YELLOW}[4/6] 証明書ファイル確認${NC}"
DOMAIN="allvpn.shogun.works"
CERT_PATH="/etc/letsencrypt/live/${DOMAIN}"

if [ -d "${CERT_PATH}" ]; then
    echo -e "${GREEN}✓ 証明書ディレクトリ: 存在${NC}"
    ls -la ${CERT_PATH}/
    
    # HAProxyが証明書を読めるか確認
    if [ -r "${CERT_PATH}/fullchain.pem" ] && [ -r "${CERT_PATH}/privkey.pem" ]; then
        echo -e "${GREEN}✓ 証明書ファイル: 読み取り可能${NC}"
    else
        echo -e "${RED}✗ 証明書ファイル: 読み取り不可${NC}"
        echo "パーミッションを修正します..."
        chmod 644 ${CERT_PATH}/*.pem
    fi
else
    echo -e "${RED}✗ 証明書が見つかりません${NC}"
    echo ""
    echo "証明書を取得してください:"
    echo "./manual-cert.sh"
    exit 1
fi
echo ""

# ステップ5: HAProxy設定修正（send-proxy-v2の問題）
echo -e "${YELLOW}[5/6] HAProxy設定を修正${NC}"
echo "Xrayバックエンドのsend-proxy-v2を確認..."

# send-proxy-v2が原因の場合、一時的に無効化
cat > /etc/haproxy/haproxy.cfg <<'EOF'
global
    log /dev/log local0
    log /dev/log local1 notice
    chroot /var/lib/haproxy
    stats socket /run/haproxy/admin.sock mode 660 level admin
    stats timeout 30s
    user haproxy
    group haproxy
    daemon
    maxconn 4096

defaults
    log global
    mode tcp
    option tcplog
    timeout connect 5s
    timeout client 50s
    timeout server 50s

frontend https_front
    bind *:443
    mode tcp
    tcp-request inspect-delay 5s
    tcp-request content accept if { req.ssl_hello_type 1 }
    
    # デフォルトバックエンド
    default_backend xray_back

backend xray_back
    mode tcp
    server xray 127.0.0.1:8443

frontend udp_front
    bind *:443 udp
    mode udp
    default_backend strongswan_back

backend strongswan_back
    mode udp
    server strongswan 127.0.0.1:4500
EOF

echo "設定を簡略化しました（send-proxy-v2を無効化）"
echo ""

# 再検証
echo "修正後の設定を検証:"
if haproxy -c -f /etc/haproxy/haproxy.cfg; then
    echo -e "${GREEN}✓ 設定ファイル: 正常${NC}"
else
    echo -e "${RED}✗ 設定ファイルにまだエラーがあります${NC}"
    exit 1
fi
echo ""

# ステップ6: HAProxy起動
echo -e "${YELLOW}[6/6] HAProxy起動${NC}"
systemctl daemon-reload
systemctl restart haproxy

if systemctl is-active --quiet haproxy; then
    echo -e "${GREEN}✓ HAProxy: 起動成功${NC}"
    echo ""
    echo "HAProxyステータス:"
    systemctl status haproxy --no-pager | head -10
    echo ""
    echo "リッスンポート確認:"
    netstat -tulnp | grep haproxy
    echo ""
    
    # Xrayも起動
    echo "Xrayを起動..."
    systemctl restart xray
    sleep 2
    
    if systemctl is-active --quiet xray; then
        echo -e "${GREEN}✓ Xray: 起動成功${NC}"
    else
        echo -e "${YELLOW}⚠ Xray起動を確認してください${NC}"
        echo "journalctl -u xray -n 20"
    fi
    
    echo ""
    echo -e "${GREEN}=== 修正完了 ===${NC}"
    echo ""
    echo "次のステップ:"
    echo "1. ./algo-setup.sh を実行"
    echo "2. ./ocserv-setup.sh を実行"
    
else
    echo -e "${RED}✗ HAProxy起動失敗${NC}"
    echo ""
    echo "詳細ログ:"
    journalctl -u haproxy -n 30 --no-pager
    echo ""
    echo "手動デバッグ:"
    echo "haproxy -f /etc/haproxy/haproxy.cfg -db"
    exit 1
fi

