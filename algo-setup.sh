#!/bin/bash

set -e

echo "=== AlgoVPN (IKEv2) セットアップ ==="

# 変数
DOMAIN="allvpn.shogun.works"

# IPv4アドレスを確実に取得
SERVER_IP=$(curl -4 -s ifconfig.me 2>/dev/null || curl -4 -s icanhazip.com 2>/dev/null || curl -4 -s api.ipify.org 2>/dev/null)

# IPv4形式の確認
if [[ ! $SERVER_IP =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "エラー: IPv4アドレスを自動取得できませんでした"
    echo "手動でサーバーのIPv4アドレスを入力してください:"
    read -r SERVER_IP
fi

# Algoインストール
if [ ! -d "/opt/algo" ]; then
    echo "AlgoVPNをダウンロード中..."
    apt install -y python3-pip python3-venv libssl-dev libffi-dev build-essential python3-dev
    cd /opt
    git clone https://github.com/trailofbits/algo.git
    cd algo
    
    # 仮想環境作成
    echo "Python仮想環境を作成中..."
    python3 -m venv env
    source env/bin/activate
    
    # pipアップグレード
    python3 -m pip install --upgrade pip setuptools wheel
    
    # requirements.txtの確認
    if [ ! -f "requirements.txt" ]; then
        echo "エラー: requirements.txt が見つかりません"
        echo "Algoリポジトリの内容を確認中..."
        ls -la
        exit 1
    fi
    
    # 依存関係インストール
    echo "依存関係をインストール中..."
    python3 -m pip install -r requirements.txt
    
    deactivate
else
    echo "AlgoVPNは既にインストールされています"
fi

cd /opt/algo

# 設定ファイルが存在しない場合のみ作成
if [ ! -f "config.cfg" ]; then
    echo "設定ファイルを作成中..."
    cat > config.cfg <<EOF
---
server_name: ${DOMAIN}
ondemand_cellular: false
ondemand_wifi: false
dns_adblocking: true
ssh_tunneling: false
wireguard_enabled: true
store_pki: true
pki_in_tmpfs: false
unattended_reboot: false

users:
  - user1
  - user2
  - user3
  - user4
  - user5

ipsec_enabled: true
dns_encryption: false
ca_password: "$(openssl rand -base64 24)"
EOF
fi

echo ""
echo "=== AlgoVPN設定準備完了 ==="
echo ""
echo "次のステップ:"
echo "1. cd /opt/algo"
echo "2. source env/bin/activate"
echo "3. ./algo"
echo ""
echo "インストールウィザードで以下を選択:"
echo "  - Install to existing Ubuntu server → Enter server IP: ${SERVER_IP}"
echo "  - ユーザー認証: 証明書認証を選択"
echo ""
echo "完了後、strongSwanがUDP 4500でリッスンします"
echo "socatがUDP 443からUDP 4500に転送します"
echo ""
echo "証明書の場所: /opt/algo/configs/[ユーザー名]/"
echo ""

read -p "今すぐAlgoVPNインストールウィザードを実行しますか? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    cd /opt/algo
    source env/bin/activate
    ./algo
fi

