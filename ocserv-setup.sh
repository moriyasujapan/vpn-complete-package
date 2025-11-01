#!/bin/bash

set -e

echo "=== OpenConnect (ocserv) セットアップ ==="

DOMAIN="allvpn.shogun.works"
CERT_DIR="/etc/letsencrypt/live/${DOMAIN}"

# ocservインストール
apt install -y ocserv gnutls-bin

# 証明書ディレクトリ作成
mkdir -p /etc/ocserv/ssl
cd /etc/ocserv/ssl

# CA証明書生成
certtool --generate-privkey --outfile ca-key.pem

cat > ca.tmpl <<EOF
cn = "VPN CA"
organization = "Shogun VPN"
serial = 1
expiration_days = 3650
ca
signing_key
cert_signing_key
crl_signing_key
EOF

certtool --generate-self-signed --load-privkey ca-key.pem \
    --template ca.tmpl --outfile ca-cert.pem

# サーバー証明書（Let's Encryptを使用）
ln -sf ${CERT_DIR}/fullchain.pem /etc/ocserv/ssl/server-cert.pem
ln -sf ${CERT_DIR}/privkey.pem /etc/ocserv/ssl/server-key.pem

# クライアント証明書生成関数
generate_client_cert() {
    local CLIENT_NAME=$1
    
    # クライアント秘密鍵
    certtool --generate-privkey --outfile ${CLIENT_NAME}-key.pem
    
    # クライアント証明書テンプレート
    cat > ${CLIENT_NAME}.tmpl <<EOF
cn = "${CLIENT_NAME}"
unit = "VPN Users"
expiration_days = 365
signing_key
tls_www_client
EOF
    
    # クライアント証明書生成
    certtool --generate-certificate --load-privkey ${CLIENT_NAME}-key.pem \
        --load-ca-certificate ca-cert.pem --load-ca-privkey ca-key.pem \
        --template ${CLIENT_NAME}.tmpl --outfile ${CLIENT_NAME}-cert.pem
    
    # PKCS12形式に変換（クライアント配布用）
    openssl pkcs12 -export -out ${CLIENT_NAME}.p12 \
        -inkey ${CLIENT_NAME}-key.pem -in ${CLIENT_NAME}-cert.pem \
        -certfile ca-cert.pem -password pass:${CLIENT_NAME}123
    
    echo "クライアント証明書生成: ${CLIENT_NAME}.p12 (パスワード: ${CLIENT_NAME}123)"
}

# 5ユーザー分の証明書生成
for i in {1..5}; do
    generate_client_cert "client${i}"
done

# ocserv設定ファイル
cat > /etc/ocserv/ocserv.conf <<EOF
# 認証方法：証明書のみ
auth = "certificate"
ca-cert = /etc/ocserv/ssl/ca-cert.pem
cert-user-oid = 2.5.4.3

# サーバー証明書
server-cert = /etc/ocserv/ssl/server-cert.pem
server-key = /etc/ocserv/ssl/server-key.pem

# リッスンアドレス（nginxプロキシ経由）
tcp-port = 10443
udp-port = 10443

# ネットワーク設定
ipv4-network = 192.168.100.0
ipv4-netmask = 255.255.255.0
dns = 1.1.1.1
dns = 8.8.8.8
tunnel-all-dns = true

# ルート設定
route = default
no-route = 192.168.0.0/255.255.0.0
no-route = 10.0.0.0/255.0.0.0

# セキュリティ設定
max-clients = 30
max-same-clients = 2
keepalive = 32400
dpd = 90
mobile-dpd = 1800
switch-to-tcp-timeout = 25
try-mtu-discovery = true
compression = true
no-compress-limit = 256

# その他
predictable-ips = true
default-domain = ${DOMAIN}
cisco-client-compat = true
dtls-legacy = true

# ログ
use-occtl = true
isolate-workers = true
EOF

# IP forwarding（既に設定済みの場合はスキップ）
if ! grep -q "net.ipv4.ip_forward=1" /etc/sysctl.conf; then
    echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
    sysctl -p
fi

# iptables設定
iptables -t nat -A POSTROUTING -s 192.168.100.0/24 -o eth0 -j MASQUERADE
iptables -A FORWARD -s 192.168.100.0/24 -j ACCEPT
iptables -A FORWARD -d 192.168.100.0/24 -j ACCEPT

# iptables永続化
mkdir -p /etc/iptables
iptables-save > /etc/iptables/rules.v4
ip6tables-save > /etc/iptables/rules.v6

# 永続化サービスが存在しない場合は作成
if [ ! -f /etc/systemd/system/iptables-restore.service ]; then
    cat > /etc/systemd/system/iptables-restore.service <<'EOFSERVICE'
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
EOFSERVICE
    
    systemctl enable iptables-restore.service
fi

# サービス起動
systemctl enable ocserv
systemctl restart ocserv

# クライアント設定情報出力
cat > /root/ocserv-credentials.txt <<EOF
=== OpenConnect クライアント設定 ===

接続先: ${DOMAIN}:443
プロトコル: AnyConnect/OpenConnect

証明書ファイル: /etc/ocserv/ssl/

クライアント証明書一覧:
$(ls -1 /etc/ocserv/ssl/*.p12)

接続コマンド例:
sudo openconnect ${DOMAIN}:443 --certificate=client1.p12

Android/iOS: 
証明書ファイル(client1.p12等)をインポート
サーバー: ${DOMAIN}
ポート: 443
EOF

echo ""
echo "=== OpenConnect セットアップ完了 ==="
echo "クライアント証明書: /etc/ocserv/ssl/*.p12"
echo "認証情報: /root/ocserv-credentials.txt"
echo ""
echo "クライアント証明書をダウンロードしてください："
echo "scp root@${DOMAIN}:/etc/ocserv/ssl/client1.p12 ."

