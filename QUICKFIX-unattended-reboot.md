# unattended_reboot エラー - クイック修正ガイド

## 🚨 エラー内容

```bash
[ERROR]: Task failed: 'unattended_reboot' is undefined
```

---

## ⚡ 最速修正方法（3分）

### 方法1: 自動修正スクリプト（推奨）

```bash
cd /root
chmod +x fix-config-emergency.sh
./fix-config-emergency.sh
```

このスクリプトが自動的に：
1. config.cfgをバックアップ
2. 不足変数を検出
3. 必要な変数を追加
4. YAML構文を検証

---

### 方法2: 手動で3行追加（最も確実）

```bash
cd /opt/algo
vim config.cfg
```

**`users:`の行の前に以下を追加:**

```yaml
pki_in_tmpfs: false
unattended_reboot: false
ssh_password_authentication: true
```

**修正例:**

```yaml
# 修正前
server_name: allvpn.shogun.works
wireguard_enabled: true
store_pki: true

users:                    ← この前に追加
  - user01
```

```yaml
# 修正後
server_name: allvpn.shogun.works
wireguard_enabled: true
store_pki: true
pki_in_tmpfs: false       ← 追加
unattended_reboot: false  ← 追加
ssh_password_authentication: true  ← 追加

users:
  - user01
```

保存して終了: `:wq`

---

### 方法3: 完全なconfig.cfgを使用

```bash
cd /opt/algo
cp config.cfg config.cfg.broken
cp /root/config.cfg.template config.cfg

# ドメインを修正
vim config.cfg
# server_name: を確認
# ca_password: をランダム文字列に変更

# 保存
:wq
```

---

## ✅ 修正確認

```bash
# 1. 必須変数があるか確認
grep -E "pki_in_tmpfs|unattended_reboot" /opt/algo/config.cfg

# 出力例（これが表示されればOK）:
# pki_in_tmpfs: false
# unattended_reboot: false

# 2. YAML構文チェック
python3 -c "import yaml; yaml.safe_load(open('/opt/algo/config.cfg'))"
# エラーがなければOK
```

---

## 🚀 AlgoVPN再実行

```bash
cd /opt/algo
source env/bin/activate
./algo
```

---

## 📋 必須変数チェックリスト

config.cfgに以下がすべて含まれていることを確認:

```yaml
✓ server_name: allvpn.shogun.works
✓ wireguard_enabled: true
✓ ipsec_enabled: true
✓ store_pki: true
✓ pki_in_tmpfs: false           ← 重要！
✓ unattended_reboot: false      ← 重要！
✓ ssh_password_authentication: true  ← 重要！
✓ ca_password: "ランダム文字列"
✓ users: [リスト]
```

---

## 🔧 よくある問題

### Q: 変数を追加したのにエラーが出る

**A: インデント（字下げ）を確認**

```yaml
# ❌ 間違い（インデントがずれている）
  unattended_reboot: false

# ✅ 正しい（先頭から、インデントなし）
unattended_reboot: false
```

YAMLはインデントに厳密です。スペースでインデントし、先頭は0文字です。

### Q: どこに追加すればいい？

**A: usersセクションの前が最適**

```yaml
server_name: allvpn.shogun.works
# ... 他の設定 ...
store_pki: true

# ↓ ここに追加
pki_in_tmpfs: false
unattended_reboot: false

users:
  - user01
```

### Q: 何個の変数を追加すればいい？

**A: 最低限3つ**

```yaml
pki_in_tmpfs: false
unattended_reboot: false  
ssh_password_authentication: true
```

完全版は8個以上ですが、エラー回避には上記3つで十分です。

---

## 📄 完全なconfig.cfg例

<details>
<summary>クリックして展開</summary>

```yaml
---
server_name: allvpn.shogun.works
ondemand_cellular: false
ondemand_wifi: false
dns_adblocking: true
ssh_tunneling: false
wireguard_enabled: true
ipsec_enabled: true
store_pki: true
pki_in_tmpfs: false
dns_encryption: false
unattended_reboot: false
unattended_reboot_time: "03:00"
unattended_upgrades_enabled: true
unattended_upgrades_blacklist: []
ssh_tunneling_max_attempts: 3
ca_expiry_days: 3650
cert_expiry_days: 365
fail2ban_enabled: false
ssh_password_authentication: true
ca_password: "AbCdEf123456GhIjKlMnOpQr"

users:
  - user01
  - user02
  # ... 残りのユーザー
```

</details>

---

## 💡 なぜこのエラーが起きるのか

AlgoVPNの最新版（2024-2025）では、多くの新しい設定変数が追加されました：

- `pki_in_tmpfs` - v1.0で追加
- `unattended_reboot` - v2.0で追加
- `ssh_password_authentication` - v2.1で追加

古いテンプレートや不完全な設定ファイルを使うと、これらの変数が不足してエラーになります。

---

## 🎯 推奨アクション

1. **今すぐ**: 方法2（手動3行追加）で修正
2. **次回**: v2.0.3パッケージを使用
3. **将来**: 定期的にAlgoVPNとスクリプトを更新

---

## 📞 それでも解決しない場合

```bash
# config.cfgの内容を確認
cat /opt/algo/config.cfg

# 構文エラーをチェック
python3 -c "import yaml, sys; yaml.safe_load(sys.stdin)" < /opt/algo/config.cfg

# エラーメッセージを記録
cd /opt/algo
source env/bin/activate
./algo 2>&1 | tee algo-error.log
cat algo-error.log
```

---

**この3つの変数を追加すれば確実に動作します！** ✅
