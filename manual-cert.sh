#!/bin/bash

# 手動証明書取得スクリプト
# 使用場面: vpn-setup.shで証明書取得に失敗した場合

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

DOMAIN="allvpn.shogun.works"
EMAIL="admin@${DOMAIN}"
SERVER_IP=$(curl -4 -s ifconfig.me)

echo -e "${GREEN}=== 手動証明書取得スクリプト ===${NC}"
echo ""
echo "ドメイン: ${DOMAIN}"
echo "サーバーIP: ${SERVER_IP}"
echo ""

# ステップ1: DNS確認
echo -e "${YELLOW}[1/5] DNS確認${NC}"
echo "DNS解決中..."
RESOLVED_IP=$(dig +short ${DOMAIN} A | tail -1)

if [ -z "$RESOLVED_IP" ]; then
    echo -e "${RED}✗ DNSレコードが見つかりません${NC}"
    echo ""
    echo "以下のDNSレコードを設定してください:"
    echo "  タイプ: A"
    echo "  名前: allvpn.shogun.works"
    echo "  値: ${SERVER_IP}"
    echo "  TTL: 3600"
    echo ""
    exit 1
elif [ "$RESOLVED_IP" = "$SERVER_IP" ]; then
    echo -e "${GREEN}✓ DNS正常: ${DOMAIN} → ${SERVER_IP}${NC}"
else
    echo -e "${YELLOW}⚠ DNS不一致:${NC}"
    echo "  期待: ${SERVER_IP}"
    echo "  実際: ${RESOLVED_IP}"
    echo ""
    echo "DNSの伝播を待つか、正しいAレコードを設定してください"
    read -p "続行しますか? (y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# ステップ2: ファイアウォール確認
echo ""
echo -e "${YELLOW}[2/5] ファイアウォール確認${NC}"

# ファイアウォール確認
echo "iptables状態:"
iptables -L INPUT -n | grep -E "dpt:80|dpt:443" || echo "ポート80/443のiptablesルールが見つかりません"

# ポート80リッスン確認
if netstat -tulnp | grep :80 > /dev/null 2>&1; then
    echo -e "${YELLOW}警告: ポート80が既に使用されています${NC}"
    netstat -tulnp | grep :80
    echo ""
    read -p "占有プロセスを停止しますか? (y/n): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        fuser -k 80/tcp 2>/dev/null || true
        sleep 2
    fi
fi

# ポート443リッスン確認
if netstat -tulnp | grep :443 > /dev/null 2>&1; then
    echo -e "${YELLOW}警告: ポート443が既に使用されています${NC}"
    netstat -tulnp | grep :443
    echo ""
    read -p "占有プロセスを停止しますか? (y/n): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        fuser -k 443/tcp 2>/dev/null || true
        sleep 2
    fi
fi

# ステップ3: Vultrファイアウォール確認
echo ""
echo -e "${YELLOW}[3/5] Vultrファイアウォール確認${NC}"
echo ""
echo "Vultrコントロールパネルで以下を確認してください:"
echo ""
echo "1. https://my.vultr.com/firewall/ にアクセス"
echo "2. このサーバーに適用されているファイアウォールグループを確認"
echo "3. 以下のルールが許可されているか確認:"
echo ""
echo "   [インバウンドルール]"
echo "   - プロトコル: TCP, ポート: 22, ソース: Anywhere"
echo "   - プロトコル: TCP, ポート: 80, ソース: Anywhere  ← 重要"
echo "   - プロトコル: TCP, ポート: 443, ソース: Anywhere"
echo "   - プロトコル: UDP, ポート: 443, ソース: Anywhere"
echo "   - プロトコル: UDP, ポート: 51820, ソース: Anywhere"
echo ""
echo "4. ルールがない場合は追加してください"
echo ""

# 外部からのポート確認
echo "外部からのポート到達性テスト中..."
echo "（このテストには時間がかかる場合があります）"

# タイムアウト付きでポート確認
timeout 5 bash -c "echo > /dev/tcp/${SERVER_IP}/80" 2>/dev/null && \
    echo -e "${GREEN}✓ ポート80: 到達可能${NC}" || \
    echo -e "${RED}✗ ポート80: 到達不可（Vultrファイアウォールを確認）${NC}"

echo ""
read -p "Vultrファイアウォール設定を確認しましたか? (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "ファイアウォール設定後に再実行してください"
    exit 1
fi

# ステップ4: サービス停止
echo ""
echo -e "${YELLOW}[4/5] サービス停止${NC}"
systemctl stop nginx 2>/dev/null || true
systemctl stop haproxy 2>/dev/null || true
systemctl stop apache2 2>/dev/null || true
echo "サービスを停止しました"

# ステップ5: 証明書取得
echo ""
echo -e "${YELLOW}[5/5] 証明書取得${NC}"
echo "Let's Encryptから証明書を取得します..."
echo ""

certbot certonly --standalone \
    -d ${DOMAIN} \
    --non-interactive \
    --agree-tos \
    -m ${EMAIL} \
    --preferred-challenges http

if [ $? -eq 0 ]; then
    echo ""
    echo -e "${GREEN}=== 証明書取得成功! ===${NC}"
    echo ""
    echo "証明書の場所:"
    ls -la /etc/letsencrypt/live/${DOMAIN}/
    echo ""
    echo "次のステップ:"
    echo "1. ./vpn-setup.sh を再実行（証明書取得をスキップします）"
    echo "   または"
    echo "2. 手動でサービスを設定"
    echo ""
    
    # サービス再起動
    echo "サービスを再起動しますか?"
    read -p "(y/n): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        systemctl start haproxy
        systemctl start nginx
        echo "サービスを起動しました"
    fi
else
    echo ""
    echo -e "${RED}=== 証明書取得失敗 ===${NC}"
    echo ""
    echo "詳細なログを確認:"
    echo "  cat /var/log/letsencrypt/letsencrypt.log"
    echo ""
    echo "考えられる原因:"
    echo "1. Vultrファイアウォールでポート80がブロックされている"
    echo "2. DNS設定が正しくない"
    echo "3. Let's Encryptのレート制限に達している"
    echo ""
    echo "トラブルシューティング:"
    echo "1. Vultrコントロールパネルでファイアウォールを確認"
    echo "2. DNSの伝播を待つ（最大48時間）"
    echo "3. レート制限の場合は1時間後に再試行"
    echo ""
    exit 1
fi

