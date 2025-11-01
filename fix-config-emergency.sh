#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}=== AlgoVPN config.cfg 緊急修正スクリプト ===${NC}"
echo ""

CONFIG_FILE="/opt/algo/config.cfg"

# config.cfgの存在確認
if [ ! -f "$CONFIG_FILE" ]; then
    echo -e "${RED}エラー: $CONFIG_FILE が見つかりません${NC}"
    echo "AlgoVPNがまだセットアップされていない可能性があります"
    exit 1
fi

# バックアップ作成
BACKUP_FILE="${CONFIG_FILE}.backup-$(date +%Y%m%d_%H%M%S)"
cp "$CONFIG_FILE" "$BACKUP_FILE"
echo -e "${GREEN}✓ バックアップ作成: $BACKUP_FILE${NC}"

# 現在の内容を表示
echo ""
echo "現在のconfig.cfg:"
echo "===================="
cat "$CONFIG_FILE"
echo "===================="
echo ""

# 不足している変数を確認
echo "不足している変数をチェック中..."
MISSING_VARS=()

grep -q "pki_in_tmpfs:" "$CONFIG_FILE" || MISSING_VARS+=("pki_in_tmpfs")
grep -q "unattended_reboot:" "$CONFIG_FILE" || MISSING_VARS+=("unattended_reboot")
grep -q "unattended_reboot_time:" "$CONFIG_FILE" || MISSING_VARS+=("unattended_reboot_time")
grep -q "ssh_password_authentication:" "$CONFIG_FILE" || MISSING_VARS+=("ssh_password_authentication")

if [ ${#MISSING_VARS[@]} -eq 0 ]; then
    echo -e "${GREEN}すべての必須変数が存在します${NC}"
    exit 0
fi

echo -e "${YELLOW}不足している変数: ${MISSING_VARS[@]}${NC}"
echo ""

read -p "これらの変数を追加しますか? (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "キャンセルしました"
    echo "元に戻す場合: cp $BACKUP_FILE $CONFIG_FILE"
    exit 0
fi

# 変数を追加
echo ""
echo "変数を追加中..."

# usersセクションの前に変数を挿入
# 一時ファイルを作成
TMP_FILE=$(mktemp)

awk '
BEGIN { added = 0 }
/^users:/ {
    if (added == 0) {
        # usersの前に必須変数を追加
        if (system("grep -q \"pki_in_tmpfs:\" '"$CONFIG_FILE"'") != 0) {
            print "pki_in_tmpfs: false"
        }
        if (system("grep -q \"unattended_reboot:\" '"$CONFIG_FILE"'") != 0) {
            print "unattended_reboot: false"
            print "unattended_reboot_time: \"03:00\""
        }
        if (system("grep -q \"ssh_password_authentication:\" '"$CONFIG_FILE"'") != 0) {
            print "ssh_password_authentication: true"
        }
        print ""
        added = 1
    }
}
{ print }
' "$CONFIG_FILE" > "$TMP_FILE"

# 元のファイルを置換
mv "$TMP_FILE" "$CONFIG_FILE"

echo -e "${GREEN}✓ 変数を追加しました${NC}"

# 修正後の内容を表示
echo ""
echo "修正後のconfig.cfg:"
echo "===================="
cat "$CONFIG_FILE"
echo "===================="
echo ""

# YAML検証
echo "YAML構文をチェック中..."
if python3 -c "import yaml; yaml.safe_load(open('$CONFIG_FILE'))" 2>/dev/null; then
    echo -e "${GREEN}✓ YAML構文は正常です${NC}"
else
    echo -e "${RED}✗ YAML構文エラーがあります${NC}"
    echo "手動で修正が必要です: vim $CONFIG_FILE"
    echo "元に戻す場合: cp $BACKUP_FILE $CONFIG_FILE"
    exit 1
fi

# 追加された変数を確認
echo ""
echo "追加された変数の確認:"
grep -E "pki_in_tmpfs|unattended_reboot|ssh_password_authentication" "$CONFIG_FILE"

echo ""
echo -e "${GREEN}修正完了！${NC}"
echo ""
echo "次のステップ:"
echo "  cd /opt/algo"
echo "  source env/bin/activate"
echo "  ./algo"
echo ""
echo "元に戻す場合:"
echo "  cp $BACKUP_FILE $CONFIG_FILE"
echo ""
