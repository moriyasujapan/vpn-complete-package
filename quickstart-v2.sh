#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}================================================${NC}"
echo -e "${BLUE}   VPN統合環境 完全自動セットアップ v2.0      ${NC}"
echo -e "${BLUE}================================================${NC}"
echo ""
echo "このスクリプトは以下をセットアップします:"
echo "  ✓ Xray (VLESS/Trojan/VMess)"
echo "  ✓ HAProxy (ポート443多重化)"
echo "  ✓ WireGuard (AlgoVPN管理)"
echo "  ✓ IKEv2 (AlgoVPN管理)"
echo "  ✓ OpenConnect (オプション)"
echo "  ✓ 証明書配布Webサーバー"
echo ""

read -p "続行しますか? (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    exit 1
fi

# ============================================================
# ステップ1: 基本VPNセットアップ (Xray + HAProxy)
# ============================================================
echo ""
echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}ステップ1/4: 基本VPNセットアップ${NC}"
echo -e "${GREEN}============================================${NC}"
echo ""

if [ -f "./vpn-setup.sh" ]; then
    chmod +x ./vpn-setup.sh
    ./vpn-setup.sh
else
    echo -e "${RED}エラー: vpn-setup.sh が見つかりません${NC}"
    exit 1
fi

# ============================================================
# ステップ2: AlgoVPN (WireGuard + IKEv2)
# ============================================================
echo ""
echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}ステップ2/4: AlgoVPN セットアップ${NC}"
echo -e "${GREEN}============================================${NC}"
echo ""

if [ -f "./algo-setup-auto.sh" ]; then
    chmod +x ./algo-setup-auto.sh
    ./algo-setup-auto.sh
else
    echo -e "${YELLOW}警告: algo-setup-auto.sh が見つかりません${NC}"
    echo "手動でAlgoVPNをセットアップしてください"
fi

# ============================================================
# ステップ3: 証明書配布Webサーバー
# ============================================================
echo ""
echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}ステップ3/4: 証明書配布Webサーバー${NC}"
echo -e "${GREEN}============================================${NC}"
echo ""

read -p "証明書配布Webサーバーをセットアップしますか? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    if [ -f "./setup-web-distribution.sh" ]; then
        chmod +x ./setup-web-distribution.sh
        ./setup-web-distribution.sh
    else
        echo -e "${YELLOW}警告: setup-web-distribution.sh が見つかりません${NC}"
    fi
else
    echo "スキップしました"
fi

# ============================================================
# ステップ4: OpenConnect (オプション)
# ============================================================
echo ""
echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}ステップ4/4: OpenConnect (オプション)${NC}"
echo -e "${GREEN}============================================${NC}"
echo ""

read -p "OpenConnectをセットアップしますか? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    if [ -f "./ocserv-setup.sh" ]; then
        chmod +x ./ocserv-setup.sh
        ./ocserv-setup.sh
    else
        echo -e "${YELLOW}警告: ocserv-setup.sh が見つかりません${NC}"
    fi
else
    echo "スキップしました"
fi

# ============================================================
# セットアップ完了
# ============================================================
echo ""
echo -e "${BLUE}================================================${NC}"
echo -e "${BLUE}      VPN統合環境セットアップ完了！           ${NC}"
echo -e "${BLUE}================================================${NC}"
echo ""

# 認証情報の表示
echo -e "${GREEN}📋 認証情報ファイル:${NC}"
[ -f "/root/vpn-credentials.txt" ] && echo "  ✓ /root/vpn-credentials.txt (Xray)"
[ -f "/root/web-distribution-credentials.txt" ] && echo "  ✓ /root/web-distribution-credentials.txt (証明書配布サイト)"

echo ""
echo -e "${GREEN}📁 証明書の場所:${NC}"
[ -d "/opt/algo/configs" ] && echo "  ✓ /opt/algo/configs/ (WireGuard/IKEv2)"

echo ""
echo -e "${GREEN}🌐 アクセス先:${NC}"
if [ -f "/root/web-distribution-credentials.txt" ]; then
    WEB_URL=$(grep "^URL:" /root/web-distribution-credentials.txt | cut -d' ' -f2)
    WEB_USER=$(grep "^ユーザー名:" /root/web-distribution-credentials.txt | cut -d' ' -f2)
    WEB_PASS=$(grep "^パスワード:" /root/web-distribution-credentials.txt | cut -d' ' -f2)
    echo "  証明書配布サイト: ${WEB_URL}"
    echo "  ユーザー名: ${WEB_USER}"
    echo "  パスワード: ${WEB_PASS}"
fi

echo ""
echo -e "${GREEN}✅ セットアップされたVPNプロトコル:${NC}"
echo "  ✓ VLESS (Xray) - ポート 443/tcp"
echo "  ✓ Trojan (Xray) - ポート 443/tcp"
echo "  ✓ VMess (Xray) - ポート 443/tcp"
[ -d "/opt/algo/configs" ] && echo "  ✓ WireGuard (AlgoVPN) - ポート 51820/udp"
[ -d "/opt/algo/configs" ] && echo "  ✓ IKEv2 (AlgoVPN) - ポート 500,4500/udp"

echo ""
echo -e "${YELLOW}📖 次のステップ:${NC}"
echo "  1. 証明書配布サイトにアクセス"
echo "  2. 各クライアントに証明書を配布"
echo "  3. VPN接続をテスト"
echo ""
echo -e "${YELLOW}🛠️ トラブルシューティング:${NC}"
echo "  サービス状態確認:"
echo "    systemctl status xray"
echo "    systemctl status haproxy"
echo "    systemctl status wg-quick@wg0"
echo "    systemctl status strongswan-starter"
echo ""
echo "  ログ確認:"
echo "    journalctl -u xray -f"
echo "    journalctl -u haproxy -f"
echo ""
echo -e "${GREEN}セットアップ完了しました！${NC}"
echo ""
