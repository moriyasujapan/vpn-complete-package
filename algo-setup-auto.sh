#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}=== AlgoVPN 完全自動セットアップ v2.0 ===${NC}"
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

# ============================================================
# rsyslog設定の修正（AlgoVPN実行前に必須）
# ============================================================
echo -e "${GREEN}[1/4] rsyslog設定を修正中...${NC}"

# /etc/rsyslog.confを修正
echo "rsyslog.confを最新のRainerScript形式に更新..."
sed -i 's/^module(load="imuxsock".*$/module(load="imuxsock" SysSock.Name="\/run\/systemd\/journal\/syslog") # provides support for local system logging/' /etc/rsyslog.conf
sed -i 's/^module(load="imklog".*$/module(load="imklog" permitnonkernelfacility="on")/' /etc/rsyslog.conf

# /etc/rsyslog.d/内の古い形式をコメントアウト
if [ -f "/etc/rsyslog.d/45-privacy-minimal.conf" ]; then
    echo "45-privacy-minimal.confの重複設定をコメントアウト..."
    sed -i '/^$ModLoad imuxsock/s/^/#/' /etc/rsyslog.d/45-privacy-minimal.conf
    sed -i '/^$ModLoad imklog/s/^/#/' /etc/rsyslog.d/45-privacy-minimal.conf
    sed -i '/^$KLogPermitNonKernelFacility/s/^/#/' /etc/rsyslog.d/45-privacy-minimal.conf
    sed -i '/^$SystemLogSocketName/s/^/#/' /etc/rsyslog.d/45-privacy-minimal.conf
fi

# 他の設定ファイルもチェック
for conf_file in /etc/rsyslog.d/*.conf; do
    if [ -f "$conf_file" ] && [ "$conf_file" != "/etc/rsyslog.d/45-privacy-minimal.conf" ]; then
        if grep -q "^\$ModLoad imuxsock" "$conf_file" || grep -q "^\$ModLoad imklog" "$conf_file"; then
            echo "$(basename $conf_file)の古い設定をコメントアウト..."
            sed -i '/^$ModLoad imuxsock/s/^/#/' "$conf_file"
            sed -i '/^$ModLoad imklog/s/^/#/' "$conf_file"
        fi
    fi
done

# rsyslog設定をテスト
echo "rsyslog設定をテスト中..."
if rsyslogd -N1; then
    echo -e "${GREEN}✓ rsyslog設定は正常です${NC}"
    systemctl restart rsyslog
else
    echo -e "${RED}✗ rsyslog設定にエラーがあります${NC}"
    echo "手動で確認してください: rsyslogd -N1"
    exit 1
fi

# ============================================================
# AlgoVPNのインストール
# ============================================================
echo -e "${GREEN}[2/4] AlgoVPNをインストール中...${NC}"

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
        build-essential python3-dev git openssh-client rsyslog
    
    echo ""
    echo "AlgoVPNをクローン中..."
    cd /opt
    git clone https://github.com/trailofbits/algo.git
    cd algo
    
    # Python仮想環境作成
    echo ""
    echo "Python仮想環境を作成中..."
    python3 -m venv env
    source env/bin/activate
    
    # pipアップグレード
    echo "pipをアップグレード中..."
    python3 -m pip install --upgrade pip setuptools wheel
    
    # 依存関係インストール
    echo ""
    echo "依存関係をインストール中..."
    if [ -f "pyproject.toml" ]; then
        echo "pyproject.toml を使用してインストール..."
        python3 -m pip install .
    elif [ -f "setup.py" ]; then
        echo "setup.py を使用してインストール..."
        python3 -m pip install .
    elif [ -f "requirements.txt" ]; then
        python3 -m pip install -r requirements.txt
    else
        echo "基本パッケージを手動インストール..."
        python3 -m pip install ansible jinja2 netaddr cryptography
    fi
    
    echo -e "${GREEN}✓ 依存関係のインストール完了${NC}"
    deactivate
fi

# ============================================================
# ユーザーリストの準備
# ============================================================
echo -e "${GREEN}[3/4] ユーザーリストを準備中...${NC}"

# algo-users.txtが存在しない場合は作成
if [ ! -f "/root/algo-users.txt" ]; then
    echo "algo-users.txtを作成します（30ユーザー）..."
    cat > /root/algo-users.txt << 'EOF'
user01
user02
user03
user04
user05
user06
user07
user08
user09
user10
user11
user12
user13
user14
user15
user16
user17
user18
user19
user20
user21
user22
user23
user24
user25
user26
user27
user28
user29
user30
EOF
    echo -e "${GREEN}✓ 30ユーザーのリストを作成しました: /root/algo-users.txt${NC}"
else
    echo "既存のalgo-users.txtを使用します"
fi

# ユーザー数を確認
USER_COUNT=$(grep -v '^$' /root/algo-users.txt | wc -l)
echo "ユーザー数: ${USER_COUNT}"

# ============================================================
# AlgoVPN設定ファイルの作成
# ============================================================
cd /opt/algo

echo "AlgoVPN設定ファイルを作成中..."

# config.cfgを作成（ユーザーリストは後で置換）
cat > config.cfg << 'EOF'
---
### Basic VPN Configuration ###

# Server name (used for certificate CN)
server_name: DOMAIN_PLACEHOLDER

# VPN clients can use on-demand WiFi/Cellular rules
ondemand_cellular: false
ondemand_wifi: false

# Enable DNS ad-blocking
dns_adblocking: true

# Enable SSH tunneling
ssh_tunneling: false

# Enable WireGuard
wireguard_enabled: true

# Enable IKEv2/IPsec
ipsec_enabled: true

# Store PKI (keys/certs) on disk
store_pki: true

# Store PKI in tmpfs (RAM disk) - security feature
pki_in_tmpfs: false

# Enable DNS encryption (DNS-over-HTTPS/TLS)
dns_encryption: false

# CA password
ca_password: "CA_PASSWORD_PLACEHOLDER"

### System Management ###

# Automatic security updates
unattended_reboot: false

# Time for automatic reboot (if enabled)
unattended_reboot_time: "03:00"

# Enable unattended upgrades
unattended_upgrades_enabled: true

# Additional packages to blacklist from auto-upgrade
unattended_upgrades_blacklist: []

### Advanced Security Options ###

# Reduce the number of SSH authentication tries
ssh_tunneling_max_attempts: 3

# Number of days before CA expires
ca_expiry_days: 3650

# Number of days before certificate expires  
cert_expiry_days: 365

### User Configuration ###

# List of VPN users
users:
  - placeholder

### Optional Configuration ###

# Algo server public IP address (auto-detected if not set)
# server_ip: 

# Cloud provider (set to 'local' for existing server)
# provider: local

# Local service configuration
# local_service_ip: 172.16.0.1
# local_service_port: 4160

# Additional security
# Enable fail2ban
fail2ban_enabled: false

# Enable SSH key authentication only
ssh_password_authentication: true
EOF

# ドメインとパスワードを実際の値に置換
sed -i "s|DOMAIN_PLACEHOLDER|${DOMAIN}|" config.cfg
sed -i "s|CA_PASSWORD_PLACEHOLDER|$(openssl rand -base64 24)|" config.cfg

# ユーザーリストを置換するスクリプトを実行
echo "config.cfgにユーザーリストを反映中..."

CONFIG_FILE="/opt/algo/config.cfg"
USERS_FILE="/root/algo-users.txt"
BACKUP_FILE="${CONFIG_FILE}.bak"

# バックアップを作成
cp "$CONFIG_FILE" "$BACKUP_FILE"

# algo-users.txtの内容をYAMLのリスト形式に整形
formatted_users=""
while IFS= read -r user; do
  # 空行をスキップ
  if [ -z "$user" ]; then
    continue
  fi
  # ユーザー名をリスト形式に整形(インデントを考慮)
  formatted_users+="  - $user\n"
done < "$USERS_FILE"

# users: の行から、次の###で始まる行までを置換
awk -v new_users="$formatted_users" '
    /^users:/ {
        print;
        printf "%s", new_users;
        found = 1;
        next;
    }
    /^###/ && found {
        print;
        found = 0;
        next;
    }
    found {
        next;
    }
    1
' "$CONFIG_FILE" > "$CONFIG_FILE.tmp" && mv "$CONFIG_FILE.tmp" "$CONFIG_FILE"

echo -e "${GREEN}✓ config.cfgのusersリストが更新されました（${USER_COUNT}人）${NC}"

# インベントリファイルも自動生成
cat > /opt/algo/inventory << EOF
[algo]
localhost ansible_connection=local

[algo:vars]
ansible_python_interpreter=/usr/bin/python3
server_name=${DOMAIN}
server_ip=${SERVER_IP}
EOF

echo -e "${GREEN}✓ インベントリファイルを作成しました${NC}"

# ============================================================
# AlgoVPN実行
# ============================================================
echo ""
echo -e "${GREEN}[4/4] AlgoVPNを実行中...${NC}"
echo ""
echo "これから自動的にAlgoVPNをセットアップします"
echo "設定内容:"
echo "  - サーバーIP: ${SERVER_IP}"
echo "  - ドメイン: ${DOMAIN}"
echo "  - ユーザー数: ${USER_COUNT}"
echo "  - WireGuard: 有効"
echo "  - IKEv2: 有効"
echo ""

read -p "AlgoVPNのインストールを開始しますか? (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "中断しました。後で手動で実行する場合:"
    echo "  cd /opt/algo"
    echo "  source env/bin/activate"
    echo "  ./algo"
    exit 0
fi

cd /opt/algo
source env/bin/activate

# 自動応答用の入力を準備
echo "AlgoVPNを自動実行中..."

# algoスクリプトまたはinstall.pyを実行
if [ -f "install.py" ]; then
    echo "install.py を使用します..."
    # 環境変数で自動応答を設定
    export ALGO_SERVER_NAME="${DOMAIN}"
    export ALGO_ONDEMAND_CELLULAR=false
    export ALGO_ONDEMAND_WIFI=false
    export ALGO_DNS_ADBLOCKING=true
    export ALGO_SSH_TUNNELING=false
    
    # 非対話モードで実行を試みる
    python3 install.py || {
        echo -e "${YELLOW}自動実行に失敗しました。対話モードで実行してください${NC}"
        echo ""
        echo "以下を選択してください:"
        echo "  1) Install to existing Ubuntu server"
        echo "  2) サーバーIP: ${SERVER_IP}"
        echo "  3) SSH user: root"
        echo ""
        python3 install.py
    }
elif [ -x "algo" ]; then
    echo "./algo を使用します..."
    ./algo || {
        echo -e "${YELLOW}エラーが発生しました${NC}"
        exit 1
    }
else
    echo -e "${RED}実行ファイルが見つかりません${NC}"
    ls -la | grep -E "algo|install"
    exit 1
fi

deactivate

echo ""
echo -e "${GREEN}=== AlgoVPNセットアップ完了 ===${NC}"
echo ""
echo "証明書とクライアント設定:"
echo "  /opt/algo/configs/${SERVER_IP}/"
echo ""
echo "次のステップ:"
echo "  1. 証明書配布用Webサーバーのセットアップ"
echo "     ./setup-web-distribution.sh"
echo ""
