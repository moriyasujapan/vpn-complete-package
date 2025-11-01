#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}=== AlgoVPN (IKEv2) 最新版セットアップ ===${NC}"
echo ""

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

echo "サーバーIP: ${SERVER_IP}"
echo "ドメイン: ${DOMAIN}"
echo ""

# 既存のAlgoを確認
if [ -d "/opt/algo" ]; then
    echo -e "${YELLOW}既存のAlgoディレクトリが見つかりました${NC}"
    read -p "削除して再インストールしますか? (y/n): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -rf /opt/algo
    fi
fi

# Algoインストール
if [ ! -d "/opt/algo" ]; then
    echo "必要なパッケージをインストール中..."
    apt update
    apt install -y python3-pip python3-venv libssl-dev libffi-dev \
        build-essential python3-dev git openssh-client
    
    echo ""
    echo "AlgoVPNをクローン中..."
    cd /opt
    git clone https://github.com/trailofbits/algo.git
    cd algo
    
    # ファイル構造確認
    echo ""
    echo "Algoの構造を確認中..."
    ls -la
    
    # 新しいAlgoの構造確認
    if [ -f "install.py" ]; then
        echo -e "${GREEN}✓ install.py が見つかりました（新しいAlgo）${NC}"
        INSTALL_METHOD="new"
    elif [ -f "algo" ] || [ -f "./algo" ]; then
        echo -e "${GREEN}✓ algo スクリプトが見つかりました${NC}"
        INSTALL_METHOD="script"
    else
        echo -e "${RED}✗ インストールファイルが見つかりません${NC}"
        echo "ディレクトリ内容:"
        ls -la
        exit 1
    fi
    
    # Python仮想環境作成
    echo ""
    echo "Python仮想環境を作成中..."
    python3 -m venv env
    source env/bin/activate
    
    # pipアップグレード
    echo "pipをアップグレード中..."
    python3 -m pip install --upgrade pip setuptools wheel
    
    # 依存関係インストール（新しい方法）
    echo ""
    echo "依存関係をインストール中..."
    
    if [ "$INSTALL_METHOD" = "new" ]; then
        # install.pyを使用する新しいAlgo
        echo "新しいAlgoの形式を検出しました"
        
        # pyproject.tomlまたはsetup.pyを確認
        if [ -f "pyproject.toml" ]; then
            echo "pyproject.toml を使用してインストール..."
            python3 -m pip install .
        elif [ -f "setup.py" ]; then
            echo "setup.py を使用してインストール..."
            python3 -m pip install .
        else
            # 手動で必要なパッケージをインストール
            echo "基本パッケージを手動インストール..."
            python3 -m pip install ansible jinja2 netaddr cryptography
        fi
    else
        # requirements.txtがある古いAlgo
        if [ -f "requirements.txt" ]; then
            python3 -m pip install -r requirements.txt
        else
            # requirements.txtがない場合は基本パッケージ
            echo "基本パッケージを手動インストール..."
            python3 -m pip install ansible jinja2 netaddr cryptography
        fi
    fi
    
    echo -e "${GREEN}✓ 依存関係のインストール完了${NC}"
    
    deactivate
else
    echo "AlgoVPNは既にインストールされています"
fi

# 設定ファイル作成
cd /opt/algo

if [ ! -f "config.cfg" ]; then
    echo ""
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
    echo -e "${GREEN}✓ 設定ファイル作成完了${NC}"
fi

echo ""
echo -e "${GREEN}=== AlgoVPN準備完了 ===${NC}"
echo ""
echo "次のステップ:"
echo ""
echo "1. AlgoVPN仮想環境に入る:"
echo "   cd /opt/algo"
echo "   source env/bin/activate"
echo ""
echo "2. Algoを実行:"
echo "   ./algo"
echo "   または"
echo "   python3 install.py  （新しいバージョンの場合）"
echo ""
echo "インストールウィザードで選択:"
echo "  - Install to existing Ubuntu server"
echo "  - サーバーIP: ${SERVER_IP}"
echo "  - ユーザー: user1, user2, user3, user4, user5"
echo ""
echo "完了後:"
echo "  - 証明書: /opt/algo/configs/[IP]/[ユーザー]/"
echo "  - strongSwan: UDP 4500でリッスン"
echo "  - socat: UDP 443 → UDP 4500 転送"
echo ""

read -p "今すぐAlgoVPNインストールを開始しますか? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    cd /opt/algo
    source env/bin/activate
    
    # 実行ファイル確認
    if [ -f "install.py" ]; then
        echo "install.py を実行します..."
        python3 install.py
    elif [ -x "algo" ]; then
        echo "./algo を実行します..."
        ./algo
    else
        echo -e "${YELLOW}実行ファイルを確認してください:${NC}"
        ls -la | grep -E "algo|install"
    fi
fi

