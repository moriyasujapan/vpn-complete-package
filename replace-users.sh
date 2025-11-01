#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}=== AlgoVPN ユーザーリスト更新ツール ===${NC}"
echo ""

CONFIG_FILE="/opt/algo/config.cfg"
USERS_FILE="algo-users.txt"
BACKUP_FILE="${CONFIG_FILE}.bak"

# カレントディレクトリのalgo-users.txtを探す
if [ ! -f "$USERS_FILE" ]; then
    # /root/algo-users.txtを探す
    if [ -f "/root/$USERS_FILE" ]; then
        USERS_FILE="/root/$USERS_FILE"
    else
        echo -e "${RED}エラー: ユーザーファイル algo-users.txt が見つかりません${NC}"
        echo ""
        echo "以下のいずれかの場所にalgo-users.txtを作成してください:"
        echo "  - カレントディレクトリ"
        echo "  - /root/algo-users.txt"
        echo ""
        echo "フォーマット例:"
        echo "---"
        echo "user01"
        echo "user02"
        echo "user03"
        echo "..."
        echo "---"
        exit 1
    fi
fi

# 設定ファイルの存在チェック
if [ ! -f "$CONFIG_FILE" ]; then
    echo -e "${RED}エラー: 設定ファイル $CONFIG_FILE が見つかりません${NC}"
    echo ""
    echo "AlgoVPNがインストールされていない可能性があります"
    echo "先に以下を実行してください:"
    echo "  ./algo-setup-auto.sh"
    exit 1
fi

# ユーザー数を確認
USER_COUNT=$(grep -v '^$' "$USERS_FILE" | wc -l)
echo "検出されたユーザー数: ${USER_COUNT}"
echo ""

# 最初の5ユーザーを表示
echo "最初の5ユーザー:"
head -5 "$USERS_FILE"
echo ""

read -p "このユーザーリストでconfig.cfgを更新しますか? (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "キャンセルしました"
    exit 0
fi

# バックアップを作成
cp "$CONFIG_FILE" "$BACKUP_FILE"
echo -e "${GREEN}✓ バックアップを作成しました: $BACKUP_FILE${NC}"

# algo-users.txtの内容をYAMLのリスト形式に整形
formatted_users=""
while IFS= read -r user; do
  # 空行と#で始まるコメント行をスキップ
  if [ -z "$user" ] || [[ $user =~ ^# ]]; then
    continue
  fi
  
  # 先頭と末尾の空白を削除
  user=$(echo "$user" | xargs)
  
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
echo ""
echo "確認:"
echo "---"
grep -A $((USER_COUNT + 2)) "^users:" "$CONFIG_FILE" | head -$((USER_COUNT + 3))
echo "---"
echo ""
echo "元に戻す場合:"
echo "  mv $BACKUP_FILE $CONFIG_FILE"
echo ""
