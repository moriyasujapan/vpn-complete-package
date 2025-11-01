#!/bin/bash

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}=== HAProxy詳細診断スクリプト ===${NC}"
echo ""

# HAProxyの詳細ログを取得
echo -e "${YELLOW}[1] HAProxyエラーログ（最新50行）${NC}"
journalctl -u haproxy --no-pager -n 50
echo ""
echo "================================================"
echo ""

# HAProxy設定ファイルを表示
echo -e "${YELLOW}[2] HAProxy設定ファイル内容${NC}"
cat /etc/haproxy/haproxy.cfg
echo ""
echo "================================================"
echo ""

# 設定ファイル検証（詳細モード）
echo -e "${YELLOW}[3] HAProxy設定検証（詳細）${NC}"
haproxy -c -V -f /etc/haproxy/haproxy.cfg
echo ""
echo "================================================"
echo ""

# ポート使用状況
echo -e "${YELLOW}[4] ポート443の使用状況${NC}"
netstat -tulnp | grep :443 || echo "ポート443は使用されていません"
echo ""
echo "================================================"
echo ""

# HAProxyの実行ディレクトリ確認
echo -e "${YELLOW}[5] HAProxyディレクトリ確認${NC}"
ls -la /var/lib/haproxy/ 2>/dev/null || echo "/var/lib/haproxy/ が存在しません"
ls -la /run/haproxy/ 2>/dev/null || echo "/run/haproxy/ が存在しません"
echo ""
echo "================================================"
echo ""

# HAProxyバージョン確認
echo -e "${YELLOW}[6] HAProxyバージョン${NC}"
haproxy -v
echo ""
echo "================================================"
echo ""

# 手動実行テスト
echo -e "${YELLOW}[7] HAProxy手動実行テスト（デバッグモード）${NC}"
echo "以下のコマンドを実行してエラーを確認:"
echo "haproxy -f /etc/haproxy/haproxy.cfg -db"
echo ""

read -p "手動実行しますか? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    timeout 5 haproxy -f /etc/haproxy/haproxy.cfg -db || echo "エラーが発生しました"
fi

