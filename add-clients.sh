#!/bin/bash

# 追加クライアント生成スクリプト
# 使用法: ./add-clients.sh [開始番号] [終了番号]

set -e

START=${1:-6}
END=${2:-30}

DOMAIN="allvpn.shogun.works"
SERVER_IP=$(curl -4 -s ifconfig.me)
WG_SERVER_PUBLIC_KEY=$(cat /etc/wireguard/server_public.key)

echo "=== クライアント追加: ${START}〜${END} ==="

# WireGuardクライアント追加
echo "[1/2] WireGuard設定追加..."
for i in $(seq $START $END); do
    CLIENT_PRIVATE_KEY=$(wg genkey)
    CLIENT_PUBLIC_KEY=$(echo ${CLIENT_PRIVATE_KEY} | wg pubkey)
    CLIENT_IP="10.8.0.$((i+1))"
    
    # サーバー設定に追加
    cat >> /etc/wireguard/wg0.conf <<EOF

[Peer]
PublicKey = ${CLIENT_PUBLIC_KEY}
AllowedIPs = ${CLIENT_IP}/32
EOF
    
    # クライアント設定ファイル
    cat > /root/wireguard-clients/client${i}.conf <<EOF
[Interface]
PrivateKey = ${CLIENT_PRIVATE_KEY}
Address = ${CLIENT_IP}/24
DNS = 1.1.1.1, 8.8.8.8

[Peer]
PublicKey = ${WG_SERVER_PUBLIC_KEY}
Endpoint = ${SERVER_IP}:51820
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
EOF
    
    echo "  client${i} 作成完了 (IP: ${CLIENT_IP})"
done

# WireGuard再起動
systemctl restart wg-quick@wg0

# OpenConnectクライアント証明書追加
echo "[2/2] OpenConnect証明書追加..."
cd /etc/ocserv/ssl

for i in $(seq $START $END); do
    CLIENT_NAME="client${i}"
    
    # 秘密鍵生成
    certtool --generate-privkey --outfile ${CLIENT_NAME}-key.pem
    
    # テンプレート作成
    cat > ${CLIENT_NAME}.tmpl <<EOF
cn = "${CLIENT_NAME}"
unit = "VPN Users"
expiration_days = 365
signing_key
tls_www_client
EOF
    
    # 証明書生成
    certtool --generate-certificate --load-privkey ${CLIENT_NAME}-key.pem \
        --load-ca-certificate ca-cert.pem --load-ca-privkey ca-key.pem \
        --template ${CLIENT_NAME}.tmpl --outfile ${CLIENT_NAME}-cert.pem
    
    # PKCS12変換
    openssl pkcs12 -export -out ${CLIENT_NAME}.p12 \
        -inkey ${CLIENT_NAME}-key.pem -in ${CLIENT_NAME}-cert.pem \
        -certfile ca-cert.pem -password pass:${CLIENT_NAME}123
    
    echo "  ${CLIENT_NAME}.p12 作成完了"
done

# ocserv再起動
systemctl restart ocserv

echo ""
echo "=== 追加完了 ==="
echo "WireGuard設定: /root/wireguard-clients/client${START}.conf 〜 client${END}.conf"
echo "OpenConnect証明書: /etc/ocserv/ssl/client${START}.p12 〜 client${END}.p12"
echo ""
echo "QRコード生成（WireGuard）:"
echo "qrencode -t ansiutf8 < /root/wireguard-clients/client${START}.conf"

