#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}=== Xray設定修正（PROXY Protocol無効化） ===${NC}"
echo ""

DOMAIN="allvpn.shogun.works"

# 認証情報取得
if [ -f /root/vpn-credentials.txt ]; then
    XRAY_UUID=$(grep "UUID:" /root/vpn-credentials.txt | head -1 | awk '{print $2}')
    TROJAN_PASSWORD=$(grep "パスワード:" /root/vpn-credentials.txt | head -1 | awk '{print $2}')
else
    echo "認証情報ファイルが見つかりません"
    XRAY_UUID=$(cat /proc/sys/kernel/random/uuid)
    TROJAN_PASSWORD=$(openssl rand -base64 16)
    echo "新しいUUID: ${XRAY_UUID}"
    echo "新しいTrojanパスワード: ${TROJAN_PASSWORD}"
fi

echo "Xray設定を修正中..."

# PROXY Protocol無効化版の設定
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

echo -e "${GREEN}✓ Xray設定を修正しました${NC}"
echo ""

# 設定検証
echo "設定ファイルを検証中..."
if /usr/local/bin/xray -test -config /usr/local/etc/xray/config.json; then
    echo -e "${GREEN}✓ Xray設定: 正常${NC}"
else
    echo -e "${RED}✗ Xray設定: エラー${NC}"
    exit 1
fi

# 認証情報を更新
cat > /root/vpn-credentials.txt <<EOF
=== VPN統合環境 認証情報 ===
生成日時: $(date)
ドメイン: ${DOMAIN}
サーバーIP: $(curl -4 -s ifconfig.me)

--- VLESS ---
UUID: ${XRAY_UUID}
アドレス: ${DOMAIN}
ポート: 443
伝送: TCP
セキュリティ: TLS
SNI: ${DOMAIN}
Flow: (空白)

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
設定ファイル: /root/wireguard-clients/

--- IKEv2/strongSwan ---
※ AlgoVPN実行後に設定されます

--- OpenConnect ---
※ ocserv手動設定が必要です
ポート: 443 (HAProxy経由)

EOF

echo ""
echo "認証情報を更新しました: /root/vpn-credentials.txt"
echo ""
echo "Xrayを再起動します..."
systemctl restart xray

sleep 2

if systemctl is-active --quiet xray; then
    echo -e "${GREEN}✓ Xray起動成功${NC}"
    echo ""
    echo "リッスンポート確認:"
    netstat -tulnp | grep xray
else
    echo -e "${RED}✗ Xray起動失敗${NC}"
    journalctl -u xray -n 20 --no-pager
    exit 1
fi

echo ""
echo -e "${GREEN}=== 修正完了 ===${NC}"
echo ""
echo "注意: VLESS Flow は空白に変更されました（xtls-rprx-visionを削除）"
echo "これによりHAProxyとの互換性が向上します"

