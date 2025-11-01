#!/bin/bash

set -e

# カラー出力
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}=== VPN統合環境構築スクリプト ===${NC}"

# 変数設定
DOMAIN="allvpn.shogun.works"
EMAIL="admin@${DOMAIN}"

# IPv4アドレスを確実に取得
echo -e "${YELLOW}サーバーIPv4アドレスを取得中...${NC}"
SERVER_IP=$(curl -4 -s ifconfig.me 2>/dev/null || curl -4 -s icanhazip.com 2>/dev/null || curl -4 -s api.ipify.org 2>/dev/null)

# IPv4形式の確認
if [[ ! $SERVER_IP =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo -e "${RED}エラー: IPv4アドレスを自動取得できませんでした${NC}"
    echo "手動でサーバーのIPv4アドレスを入力してください:"
    read -r SERVER_IP
    if [[ ! $SERVER_IP =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo -e "${RED}無効なIPアドレスです${NC}"
        exit 1
    fi
fi

MAX_CLIENTS=30

echo -e "${YELLOW}ドメイン: ${DOMAIN}${NC}"
echo -e "${YELLOW}サーバーIP (IPv4): ${SERVER_IP}${NC}"
echo -e "${YELLOW}最大クライアント数: ${MAX_CLIENTS}${NC}"
echo -e "${YELLOW}WireGuard: AlgoVPN管理 (自動セットアップ)${NC}"
echo -e "${YELLOW}IKEv2: AlgoVPN管理 (自動セットアップ)${NC}"

# 確認
read -p "続行しますか？ (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    exit 1
fi

# システム更新
echo -e "${GREEN}[1/9] システム更新中...${NC}"
apt update && apt upgrade -y

# 必要パッケージインストール
echo -e "${GREEN}[2/9] 基本パッケージインストール中...${NC}"

# UFWとiptables-persistentの競合を避けるため、UFWは使用しない
# 代わりにiptablesを直接管理
export DEBIAN_FRONTEND=noninteractive

apt install -y \
    curl \
    wget \
    git \
    unzip \
    certbot \
    python3-certbot-nginx \
    haproxy \
    nginx \
    iptables \
    net-tools \
    jq \
    socat \
    dnsutils

# netfilter-persistentをインストール（UFW無し）
echo iptables-persistent iptables-persistent/autosave_v4 boolean true | debconf-set-selections
echo iptables-persistent iptables-persistent/autosave_v6 boolean true | debconf-set-selections
apt install -y netfilter-persistent iptables-persistent

# ファイアウォール設定（iptables直接管理）
echo -e "${GREEN}[3/9] ファイアウォール設定中...${NC}"

# 既存ルールをクリア
iptables -F
iptables -X
iptables -t nat -F
iptables -t nat -X
iptables -t mangle -F
iptables -t mangle -X

# デフォルトポリシー
iptables -P INPUT ACCEPT
iptables -P FORWARD ACCEPT
iptables -P OUTPUT ACCEPT

# ループバック許可
iptables -A INPUT -i lo -j ACCEPT
iptables -A OUTPUT -o lo -j ACCEPT

# 確立済み接続を許可
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# SSH許可 (重要!)
iptables -A INPUT -p tcp --dport 22 -j ACCEPT

# HTTP/HTTPS許可
iptables -A INPUT -p tcp --dport 80 -j ACCEPT
iptables -A INPUT -p tcp --dport 443 -j ACCEPT
iptables -A INPUT -p udp --dport 443 -j ACCEPT

# AlgoVPN用ポート (WireGuard + IKEv2)
iptables -A INPUT -p udp --dport 51820 -j ACCEPT  # WireGuard
iptables -A INPUT -p udp --dport 4500 -j ACCEPT   # IPsec NAT-T
iptables -A INPUT -p udp --dport 500 -j ACCEPT    # IKE

# ICMP (ping) 許可
iptables -A INPUT -p icmp -j ACCEPT

# iptablesルールを保存
netfilter-persistent save

echo -e "${GREEN}ファイアウォール設定完了${NC}"

# Xrayインストール
echo -e "${GREEN}[4/9] Xrayインストール中...${NC}"
bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install

# UUID生成
XRAY_UUID=$(cat /proc/sys/kernel/random/uuid)
TROJAN_PASSWORD=$(openssl rand -base64 16)

# Xray設定ファイル作成
cat > /usr/local/etc/xray/config.json <<EOF
{
  "log": {
    "loglevel": "warning"
  },
  "inbounds": [
    {
      "port": 8443,
      "listen": "127.0.0.1",
      "protocol": "vless",
      "settings": {
        "clients": [
          {
            "id": "${XRAY_UUID}",
            "flow": ""
          }
        ],
        "decryption": "none",
        "fallbacks": [
          {
            "dest": 8444,
            "xver": 0
          }
        ]
      },
      "streamSettings": {
        "network": "tcp",
        "security": "tls",
        "tlsSettings": {
          "alpn": ["http/1.1"],
          "certificates": [
            {
              "certificateFile": "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem",
              "keyFile": "/etc/letsencrypt/live/${DOMAIN}/privkey.pem"
            }
          ]
        }
      }
    },
    {
      "port": 8444,
      "listen": "127.0.0.1",
      "protocol": "trojan",
      "settings": {
        "clients": [
          {
            "password": "${TROJAN_PASSWORD}"
          }
        ],
        "fallbacks": [
          {
            "dest": 8080
          }
        ]
      },
      "streamSettings": {
        "network": "tcp",
        "security": "none"
      }
    },
    {
      "port": 8445,
      "listen": "127.0.0.1",
      "protocol": "vmess",
      "settings": {
        "clients": [
          {
            "id": "${XRAY_UUID}",
            "alterId": 0
          }
        ]
      },
      "streamSettings": {
        "network": "ws",
        "wsSettings": {
          "path": "/vmess"
        }
      }
    }
  ],
  "outbounds": [
    {
      "protocol": "freedom",
      "settings": {}
    }
  ]
}
EOF

# nginx設定
echo -e "${GREEN}[5/9] Nginx設定中...${NC}"
cat > /etc/nginx/sites-available/default <<EOF
server {
    listen 8080 default_server;
    server_name ${DOMAIN};
    
    root /var/www/html;
    index index.html;
    
    location / {
        try_files \$uri \$uri/ =404;
    }
    
    location /vmess {
        proxy_pass http://127.0.0.1:8445;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    }
}

server {
    listen 9443 ssl http2;
    server_name ${DOMAIN};
    
    ssl_certificate /etc/letsencrypt/live/${DOMAIN}/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/${DOMAIN}/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;
    
    location / {
        proxy_pass http://127.0.0.1:10443;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
    }
}
EOF

# 証明書取得
echo -e "${GREEN}[6/9] SSL証明書取得中...${NC}"

# ポート80/443が開いているか確認
echo "ポート80/443の確認中..."
iptables -L INPUT -n | grep -E "dpt:80|dpt:443" || echo "iptablesルールを確認してください"

# 既存サービスを停止
systemctl stop nginx haproxy 2>/dev/null || true

# ポート80が使用されていないか確認
if netstat -tulnp | grep :80 > /dev/null 2>&1; then
    echo -e "${YELLOW}警告: ポート80が使用されています${NC}"
    netstat -tulnp | grep :80
    echo "占有しているプロセスを停止します..."
    fuser -k 80/tcp 2>/dev/null || true
    sleep 2
fi

echo ""
echo -e "${YELLOW}=== 重要 ===${NC}"
echo "証明書取得には以下が必要です:"
echo "1. DNSレコード: allvpn.shogun.works → ${SERVER_IP}"
echo "2. ポート80/443がインターネットからアクセス可能"
echo ""
echo "Vultrのファイアウォール設定を確認してください:"
echo "https://my.vultr.com/firewall/"
echo ""
echo "ファイアウォールグループで以下を許可:"
echo "- TCP 80"
echo "- TCP 443"
echo "- UDP 443"
echo "- UDP 51820"
echo ""
read -p "準備ができたら Enter を押してください..." dummy

# DNS確認
echo "DNS解決確認中..."
RESOLVED_IP=$(dig +short ${DOMAIN} A | tail -1)
if [ "$RESOLVED_IP" = "$SERVER_IP" ]; then
    echo -e "${GREEN}✓ DNS正常: ${DOMAIN} → ${SERVER_IP}${NC}"
else
    echo -e "${RED}✗ DNS不一致:${NC}"
    echo "  期待: ${SERVER_IP}"
    echo "  実際: ${RESOLVED_IP}"
    echo ""
    echo "DNSが伝播するまで待つか、手動で証明書を取得してください"
    read -p "続行しますか? (y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# 証明書取得
certbot certonly --standalone -d ${DOMAIN} --non-interactive --agree-tos -m ${EMAIL} || {
    echo -e "${RED}証明書取得失敗。${NC}"
    echo ""
    echo "考えられる原因:"
    echo "1. Vultrのファイアウォールでポート80/443がブロックされている"
    echo "2. DNSレコードが正しく設定されていない"
    echo "3. 別のプロセスがポート80を使用している"
    echo ""
    echo "手動で証明書を取得する場合:"
    echo "  systemctl stop nginx haproxy"
    echo "  certbot certonly --standalone -d ${DOMAIN}"
    echo ""
    exit 1
}

# HAProxy設定
echo -e "${GREEN}[7/9] HAProxy設定中...${NC}"

# chrootディレクトリ作成
mkdir -p /var/lib/haproxy
mkdir -p /run/haproxy
chown -R haproxy:haproxy /var/lib/haproxy /run/haproxy
chmod 755 /var/lib/haproxy /run/haproxy

cat > /etc/haproxy/haproxy.cfg <<EOF
global
    log /dev/log local0
    log /dev/log local1 notice
    chroot /var/lib/haproxy
    stats socket /run/haproxy/admin.sock mode 660 level admin expose-fd listeners
    stats timeout 30s
    user haproxy
    group haproxy
    daemon
    maxconn 4096

defaults
    log global
    mode tcp
    option tcplog
    option dontlognull
    timeout connect 5000ms
    timeout client 50000ms
    timeout server 50000ms

frontend https_front
    bind *:443
    mode tcp
    tcp-request inspect-delay 5s
    tcp-request content accept if { req.ssl_hello_type 1 }
    
    default_backend xray_back

backend xray_back
    mode tcp
    option tcp-check
    server xray 127.0.0.1:8443 check inter 10s fall 3 rise 2
EOF

# UDP転送はsocatで行う
echo "socatをインストール中..."
apt install -y socat

# socat systemdサービス作成（UDP 443 → UDP 4500）
cat > /etc/systemd/system/udp-forward-ikev2.service <<'EOFSERVICE'
[Unit]
Description=UDP 443 to 4500 forwarding for IKEv2
After=network.target

[Service]
Type=simple
ExecStart=/usr/bin/socat -T15 UDP4-RECVFROM:443,fork UDP4-SENDTO:127.0.0.1:4500
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOFSERVICE

systemctl daemon-reload
systemctl enable udp-forward-ikev2.service

# IP forwarding有効化
echo -e "${GREEN}[8/9] カーネル設定...${NC}"
cat >> /etc/sysctl.conf <<'EOFSYSCTL'
net.ipv4.ip_forward=1
net.ipv6.conf.all.forwarding=1
EOFSYSCTL
sysctl -p

echo -e "${YELLOW}=== 注意 ===${NC}"
echo -e "${YELLOW}WireGuardはAlgoVPNで自動セットアップされます${NC}"
echo -e "${YELLOW}このスクリプト完了後、algo-setup.sh を実行してください${NC}"

# iptablesルール永続化設定
mkdir -p /etc/iptables
cat > /etc/systemd/system/iptables-restore.service <<EOF
[Unit]
Description=Restore iptables rules
Before=network-pre.target
Wants=network-pre.target

[Service]
Type=oneshot
ExecStart=/sbin/iptables-restore /etc/iptables/rules.v4
ExecStart=/sbin/ip6tables-restore /etc/iptables/rules.v6
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

# 現在のルールを保存
iptables-save > /etc/iptables/rules.v4
ip6tables-save > /etc/iptables/rules.v6

# サービス有効化
systemctl enable iptables-restore.service

# サービス有効化と起動
systemctl enable xray
systemctl start xray
systemctl enable haproxy
systemctl start haproxy
systemctl enable udp-forward-ikev2
systemctl start udp-forward-ikev2
systemctl enable nginx
systemctl start nginx

# 設定情報保存
cat > /root/vpn-credentials.txt <<EOF
=== VPN統合環境 認証情報 ===
生成日時: $(date)
ドメイン: ${DOMAIN}
サーバーIP: ${SERVER_IP}

--- VLESS ---
UUID: ${XRAY_UUID}
アドレス: ${DOMAIN}
ポート: 443
伝送: TCP
セキュリティ: TLS
SNI: ${DOMAIN}
Flow: (空白 - Flowなし)

--- Trojan ---
パスワード: ${TROJAN_PASSWORD}
アドレス: ${DOMAIN}
ポート: 443
セキュリティ: TLS
SNI: ${DOMAIN}

--- VMess ---
UUID: ${XRAY_UUID}
アドレス: ${DOMAIN}
ポート: 443
伝送: WebSocket
パス: /vmess
TLS: 有効

--- WireGuard ---
※ AlgoVPNで自動セットアップされます
  ./algo-setup.sh または ./algo-setup-new.sh を実行してください
  ポート: 51820/udp
  設定ファイル: /opt/algo/configs/ (AlgoVPN実行後)

--- IKEv2/strongSwan ---
※ AlgoVPNで自動セットアップされます  
  ./algo-setup.sh または ./algo-setup-new.sh を実行してください
  ポート: 500,4500/udp
  証明書: /opt/algo/configs/ (AlgoVPN実行後)

--- OpenConnect ---
※ ocserv手動設定が必要です
ポート: 443 (HAProxy経由 -> 9443)

EOF

echo -e "${GREEN}=== 基本構築完了 ===${NC}"
echo -e "${YELLOW}認証情報: /root/vpn-credentials.txt${NC}"
echo ""
echo -e "${RED}次のステップ:${NC}"
echo "1. AlgoVPNでWireGuardとIKEv2を設定:"
echo "   ./algo-setup-new.sh  (推奨 - 最新版対応)"
echo "   または"
echo "   ./algo-setup.sh"
echo ""
echo "2. ocservを手動でインストール・設定 (オプション):"
echo "   ./ocserv-setup.sh"
echo ""
echo "3. 各プロトコルの接続テスト"
echo ""
echo -e "${YELLOW}設定されたVPNプロトコル:${NC}"
echo "  ✓ Xray (VLESS/Trojan/VMess) - ポート 443"
echo "  ○ WireGuard - ポート 51820 (AlgoVPN実行後)"
echo "  ○ IKEv2 - ポート 500,4500 (AlgoVPN実行後)"
echo "  ○ OpenConnect - ポート 443→9443 (ocserv-setup.sh実行後)"

