# VPN統合環境構築パッケージ v2.0 - 完全ガイド

## 🎉 v2.0 の新機能

### ✨ **追加された機能**

1. **rsyslog自動修正** ⭐⭐⭐
   - AlgoVPN実行前のrsyslog設定競合を自動解決
   - モジュール重複読み込みエラーを完全回避
   - RainerScript形式への自動変換

2. **30ユーザー自動設定** ⭐⭐⭐
   - `algo-users.txt`で簡単にユーザー管理
   - デフォルトで30ユーザー自動生成
   - ユーザーリスト置換スクリプト付属

3. **証明書配布Webサーバー** ⭐⭐⭐ **NEW!**
   - Basic認証付きHTTPSサイト
   - 証明書の安全な配布
   - 美しいWebインターフェース
   - 自動ファイル一覧生成

4. **完全自動化** ⭐⭐
   - 対話を最小限に削減
   - サーバーIP自動検出
   - 設定ファイル自動生成

---

## 📦 パッケージ内容

| ファイル | 説明 | 必須 |
|---------|------|-----|
| `quickstart-v2.sh` | 完全自動セットアップ | ⭐ 推奨 |
| `vpn-setup.sh` | Xray + HAProxy | ✅ 必須 |
| `algo-setup-auto.sh` | AlgoVPN自動セットアップ | ✅ 必須 |
| `setup-web-distribution.sh` | 証明書配布サイト | ⭕ オプション |
| `replace-users.sh` | ユーザーリスト更新 | ⭕ ツール |
| `algo-users.txt` | ユーザーリスト(30人) | 📝 設定 |
| `ocserv-setup.sh` | OpenConnect | ⭕ オプション |

---

## 🚀 クイックスタート

### 前提条件

```bash
# サーバー: Ubuntu 24.04 LTS (Vultr推奨)
# CPU: 2コア以上
# RAM: 4GB以上
# ディスク: 40GB以上
```

### DNSレコード設定

```
A: allvpn.shogun.works → [サーバーIP]
A: certs.allvpn.shogun.works → [サーバーIP]
```

### インストール

```bash
# 1. パッケージ転送
scp vpn-complete-package-v2.0.tar.gz root@YOUR_SERVER_IP:/root/

# 2. サーバーにSSH接続
ssh root@YOUR_SERVER_IP

# 3. 展開
cd /root
tar xzf vpn-complete-package-v2.0.tar.gz
chmod +x *.sh

# 4. 実行（完全自動）
./quickstart-v2.sh
```

これだけで完了です！

---

## 🔧 詳細インストール手順

### オプション1: 完全自動（推奨）

```bash
./quickstart-v2.sh
```

すべてを自動でセットアップします。

### オプション2: ステップバイステップ

#### ステップ1: 基本VPNセットアップ

```bash
./vpn-setup.sh
```

**セットアップ内容:**
- Xray (VLESS/Trojan/VMess)
- HAProxy (ポート443多重化)
- Nginx (フォールバック)
- iptables設定
- Let's Encrypt証明書

#### ステップ2: AlgoVPN

```bash
./algo-setup-auto.sh
```

**セットアップ内容:**
- rsyslog設定の自動修正 ✨
- AlgoVPNのインストール
- 30ユーザーの自動生成 ✨
- WireGuard設定
- IKEv2設定
- 証明書の自動生成

#### ステップ3: 証明書配布サイト（推奨）

```bash
./setup-web-distribution.sh
```

**セットアップ内容:**
- HTTPS Webサーバー
- Basic認証
- 証明書ファイルの公開
- 美しいWebインターフェース

#### ステップ4: OpenConnect（オプション）

```bash
./ocserv-setup.sh
```

---

## 👥 ユーザー管理

### デフォルトユーザー

パッケージには30ユーザーのリストが含まれています：

```
user01, user02, user03, ..., user30
```

### カスタムユーザーリスト

#### 方法1: algo-users.txtを編集

```bash
# ユーザーリストを編集
vim algo-users.txt
```

**フォーマット:**
```
user01
user02
custom_user
john_doe
...
```

#### 方法2: 既存config.cfgを更新

```bash
# algo-users.txtの内容でconfig.cfgを更新
./replace-users.sh
```

このスクリプトは：
- `algo-users.txt`を読み込み
- `/opt/algo/config.cfg`のusersセクションを置換
- バックアップを自動作成

---

## 🔐 証明書配布サイト

### アクセス方法

```
URL: https://certs.allvpn.shogun.works
ユーザー名: vpnuser
パスワード: [自動生成またはカスタム]
```

認証情報は以下に保存されます：
```bash
cat /root/web-distribution-credentials.txt
```

### 利用可能なファイル

**証明書配布サイトから以下をダウンロード可能:**

| ファイル | プロトコル | プラットフォーム |
|---------|----------|----------------|
| `user##.conf` | WireGuard | 全プラットフォーム |
| `user##.mobileconfig` | IKEv2 | iOS/macOS |
| `user##.p12` | IKEv2 | Windows/Linux |
| `vpn-credentials.txt` | Xray | 全プラットフォーム |

### Webインターフェース機能

- 📱 レスポンシブデザイン
- 🔍 ファイル検索
- 📥 ワンクリックダウンロード
- 📖 接続手順ガイド
- 🎨 美しいUI

---

## 🐛 トラブルシューティング

### rsyslogエラー

**問題:**
```
rsyslogd: module 'imuxsock' already in this config, cannot be added
```

**解決策:**
```bash
# スクリプトが自動修正しますが、手動の場合:
sed -i 's/^module(load="imuxsock".*$/module(load="imuxsock" SysSock.Name="\/run\/systemd\/journal\/syslog")/' /etc/rsyslog.conf
sed -i '/^$ModLoad imuxsock/s/^/#/' /etc/rsyslog.d/*.conf
systemctl restart rsyslog
rsyslogd -N1  # テスト
```

### ユーザー数が30人にならない

**原因:**
- `algo-users.txt`が存在しない
- `config.cfg`のusersセクションが正しくない

**解決策:**
```bash
# algo-users.txtを確認
cat algo-users.txt | wc -l  # 30行あるはず

# ユーザーリストを再適用
./replace-users.sh

# config.cfgを確認
grep -A 32 "^users:" /opt/algo/config.cfg
```

### 証明書配布サイトにアクセスできない

**確認項目:**

1. **DNS設定**
```bash
dig +short certs.allvpn.shogun.works
# サーバーIPが返ってくることを確認
```

2. **Nginx状態**
```bash
systemctl status nginx
nginx -t  # 設定テスト
```

3. **ファイアウォール**
```bash
iptables -L -n | grep 443
# 443/tcpが許可されていることを確認
```

4. **SSL証明書**
```bash
ls -la /etc/letsencrypt/live/certs.allvpn.shogun.works/
```

### AlgoVPN実行エラー

**エラー: タスク失敗**

```bash
# ログ確認
journalctl -xe

# rsyslog設定再確認
rsyslogd -N1

# 手動実行
cd /opt/algo
source env/bin/activate
./algo
```

**エラー: SSH接続失敗**

```bash
# inventory確認
cat /opt/algo/inventory

# localhostの場合、SSH不要
# server_ip が正しいことを確認
```

---

## 📊 サービス管理

### 状態確認

```bash
# すべてのVPNサービス
systemctl status xray
systemctl status haproxy
systemctl status nginx
systemctl status wg-quick@wg0
systemctl status strongswan-starter

# 証明書配布サイト
systemctl status nginx
curl -I https://certs.allvpn.shogun.works
```

### ログ確認

```bash
# リアルタイムログ
journalctl -u xray -f
journalctl -u haproxy -f
journalctl -u strongswan -f

# エラーログ
tail -f /var/log/nginx/vpn-certs-error.log
```

### サービス再起動

```bash
# 個別再起動
systemctl restart xray
systemctl restart haproxy
systemctl restart wg-quick@wg0

# 全サービス再起動
systemctl restart xray haproxy nginx wg-quick@wg0 strongswan-starter
```

---

## 🔒 セキュリティ

### Basic認証のパスワード変更

```bash
# 新しいパスワードを設定
htpasswd -b /etc/nginx/auth/.htpasswd vpnuser NEW_PASSWORD

# Nginx再起動
systemctl restart nginx
```

### ファイアウォール

```bash
# 現在のルール確認
iptables -L -n

# ルール追加
iptables -A INPUT -p tcp --dport PORT -j ACCEPT
netfilter-persistent save
```

### SSL証明書更新

```bash
# 手動更新
certbot renew

# 自動更新テスト
certbot renew --dry-run
```

---

## 📱 クライアント設定

### WireGuard

#### iOS/Android
1. WireGuardアプリをインストール
2. 証明書配布サイトから`user##.conf`をダウンロード
3. アプリで「トンネルを追加」→「ファイルから作成」
4. 接続

#### Windows/macOS/Linux
```bash
# 設定ファイルをコピー
sudo cp user01.conf /etc/wireguard/

# 接続
sudo wg-quick up user01

# 自動起動
sudo systemctl enable wg-quick@user01
```

### IKEv2

#### iOS/macOS
1. `user##.mobileconfig`をダウンロード
2. ファイルをメール/AirDropで送信
3. プロファイルをインストール
4. 設定 → VPN → 接続

#### Windows
1. `user##.p12`をダウンロード
2. 証明書をインポート
3. VPN接続を作成
4. 接続タイプ: IKEv2

### VLESS/Trojan (Xray)

#### Android
1. v2rayNGをインストール
2. `vpn-credentials.txt`から接続情報を確認
3. 手動設定またはQRコード

#### iOS
1. Shadowrocketをインストール ($2.99)
2. サーバー追加
3. 接続情報を入力

---

## 🎯 パフォーマンスチューニング

### 同時接続数の増加

```bash
# /opt/algo/config.cfg を編集
# ユーザー数を増やす

# config.cfgを再生成
./replace-users.sh
```

### HAProxy最適化

```bash
vim /etc/haproxy/haproxy.cfg

# maxconnを増やす
global
    maxconn 8192  # デフォルト: 4096
```

### カーネルパラメータ

```bash
# /etc/sysctl.conf
net.core.rmem_max = 134217728
net.core.wmem_max = 134217728
net.ipv4.tcp_rmem = 4096 87380 67108864
net.ipv4.tcp_wmem = 4096 65536 67108864

# 適用
sysctl -p
```

---

## 📈 モニタリング

### 接続状態

```bash
# WireGuard接続数
sudo wg show

# IKEv2接続数
sudo ipsec status

# HAProxy統計
echo "show stat" | socat stdio /run/haproxy/admin.sock
```

### リソース使用量

```bash
# CPU/メモリ
htop

# ディスク使用量
df -h

# ネットワーク帯域幅
iftop
```

---

## 🔄 バックアップ

### 重要なファイル

```bash
# 設定ファイル
/opt/algo/config.cfg
/etc/xray/config.json
/etc/haproxy/haproxy.cfg
/etc/nginx/sites-available/vpn-certs

# 証明書
/etc/letsencrypt/live/
/opt/algo/configs/

# 認証情報
/root/vpn-credentials.txt
/root/web-distribution-credentials.txt
/etc/nginx/auth/.htpasswd
```

### バックアップスクリプト

```bash
#!/bin/bash
BACKUP_DIR="/root/vpn-backup-$(date +%Y%m%d)"
mkdir -p $BACKUP_DIR

cp -r /opt/algo/configs $BACKUP_DIR/
cp /opt/algo/config.cfg $BACKUP_DIR/
cp /etc/xray/config.json $BACKUP_DIR/
cp /root/*.txt $BACKUP_DIR/
tar czf $BACKUP_DIR.tar.gz $BACKUP_DIR
```

---

## 🆕 v2.0の変更点

### v1.6 → v2.0

| 項目 | v1.6 | v2.0 | 改善 |
|-----|------|------|-----|
| rsyslog対応 | ❌ 手動 | ✅ 自動 | ⭐⭐⭐ |
| ユーザー管理 | 🤷 手動入力 | ✅ ファイル管理 | ⭐⭐⭐ |
| 証明書配布 | ❌ なし | ✅ Webサイト | ⭐⭐⭐ |
| 自動化レベル | ⭐⭐ | ⭐⭐⭐ | ⬆️ |
| UI/UX | テキスト | Web | ⬆️⬆️ |

---

## 💡 よくある質問

### Q: なぜrsyslogを修正する必要がある？

A: Ubuntu 24のAlgoVPNでは、rsyslogモジュールの重複読み込みエラーが発生します。v2.0では自動的に修正します。

### Q: ユーザー数は30人固定？

A: いいえ。`algo-users.txt`を編集して任意の数に変更できます。

### Q: 証明書配布サイトは必須？

A: オプションです。手動で証明書をコピーすることもできます。ただし、Webサイトの方が便利です。

### Q: Basic認証は安全？

A: HTTPS + Basic認証で十分安全です。さらにセキュリティを高めたい場合は、IP制限やクライアント証明書認証を追加できます。

### Q: 既存のv1.6環境をアップグレードできる？

A: 可能です。ただし、完全な再構築を推奨します。

---

## 📞 サポート

### ログの収集

問題が発生した場合、以下の情報を収集してください：

```bash
# システム情報
uname -a
lsb_release -a

# サービス状態
systemctl status xray haproxy nginx wg-quick@wg0

# ログ（最後の100行）
journalctl -u xray -n 100 > xray.log
journalctl -u haproxy -n 100 > haproxy.log

# 設定ファイル
cat /opt/algo/config.cfg > config.txt
```

---

## 📚 参考リンク

- [Xray公式](https://xtls.github.io/)
- [AlgoVPN GitHub](https://github.com/trailofbits/algo)
- [WireGuard公式](https://www.wireguard.com/)
- [HAProxy ドキュメント](https://www.haproxy.org/)

---

**v2.0で最高のVPN環境を構築しましょう！** 🚀
