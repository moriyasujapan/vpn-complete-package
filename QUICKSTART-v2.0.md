# 🚀 VPN統合環境 v2.0 - クイックセットアップガイド

## ✨ v2.0 の特徴

1. ✅ **rsyslog自動修正** - AlgoVPNエラーを完全回避
2. ✅ **30ユーザー自動設定** - algo-users.txtで簡単管理
3. ✅ **証明書配布Webサイト** - Basic認証付きHTTPS
4. ✅ **完全自動化** - 対話を最小限に

---

## 📋 前提条件

```yaml
サーバー: Ubuntu 24.04 LTS (Vultr推奨)
CPU: 2コア以上
RAM: 4GB以上
ディスク: 40GB以上
ドメイン: allvpn.shogun.works, certs.allvpn.shogun.works
```

---

## 🎯 DNSレコード設定（重要！）

Vultr/Cloudflare/お名前.comなどで以下を設定：

```dns
A: allvpn.shogun.works → [サーバーIP]
A: certs.allvpn.shogun.works → [サーバーIP]
```

---

## ⚡ インストール手順（5分）

### ステップ1: パッケージ転送

```bash
scp vpn-complete-package-v2.0.tar.gz root@YOUR_SERVER_IP:/root/
```

### ステップ2: 展開

```bash
ssh root@YOUR_SERVER_IP
cd /root
tar xzf vpn-complete-package-v2.0.tar.gz
chmod +x *.sh
```

### ステップ3: 実行

```bash
./quickstart-v2.sh
```

**たったこれだけ！** 🎉

---

## 🔧 カスタマイズ（オプション）

### ユーザー数を変更

```bash
# algo-users.txtを編集（デフォルト30ユーザー）
vim algo-users.txt
```

**フォーマット例:**
```
user01
user02
john_doe
jane_smith
...
```

### ユーザーリストを反映

```bash
# AlgoVPN実行前に
./replace-users.sh
```

---

## 📱 クライアント接続

### 証明書ダウンロード

1. ブラウザで `https://certs.allvpn.shogun.works` にアクセス
2. Basic認証でログイン（認証情報は `/root/web-distribution-credentials.txt` に保存）
3. 必要な証明書をダウンロード

### WireGuard接続

```bash
# iOS/Android
1. WireGuardアプリをインストール
2. user##.conf をダウンロード
3. アプリでインポート
4. 接続

# Linux/macOS
sudo cp user01.conf /etc/wireguard/
sudo wg-quick up user01
```

### IKEv2接続

```bash
# iOS/macOS
1. user##.mobileconfig をダウンロード
2. プロファイルをインストール
3. 設定 → VPN → 接続
```

---

## 🐛 トラブルシューティング

### rsyslogエラー

```bash
# 自動修正されますが、手動の場合:
rsyslogd -N1  # テスト
systemctl restart rsyslog
```

### ユーザー数が反映されない

```bash
# algo-users.txtを確認
cat algo-users.txt | wc -l

# 再適用
./replace-users.sh
```

### サービス状態確認

```bash
systemctl status xray haproxy nginx wg-quick@wg0
journalctl -u xray -f
```

---

## 📊 セットアップされる内容

| プロトコル | ポート | 用途 |
|----------|--------|------|
| VLESS | 443/tcp | 検閲回避 |
| Trojan | 443/tcp | 検閲回避 |
| VMess | 443/tcp | 検閲回避 |
| WireGuard | 51820/udp | 日常使用 |
| IKEv2 | 500,4500/udp | iOS/macOS |

---

## 🎁 ボーナス機能

### 証明書配布サイト機能

- 🔒 Basic認証
- 📱 レスポンシブデザイン
- 📥 ワンクリックダウンロード
- 📖 接続手順ガイド付き

### アクセス情報

```bash
# 認証情報を確認
cat /root/web-distribution-credentials.txt
```

---

## 📞 サポート

### 認証情報の確認

```bash
# Xray (VLESS/Trojan/VMess)
cat /root/vpn-credentials.txt

# 証明書配布サイト
cat /root/web-distribution-credentials.txt

# AlgoVPN証明書
ls /opt/algo/configs/
```

### ログ確認

```bash
journalctl -u xray -f
journalctl -u haproxy -f
tail -f /var/log/nginx/vpn-certs-error.log
```

---

## ✅ セットアップ完了チェックリスト

- [ ] DNSレコード設定完了
- [ ] quickstart-v2.sh 実行完了
- [ ] 証明書配布サイトにアクセス可能
- [ ] WireGuard接続テスト成功
- [ ] IKEv2接続テスト成功（iOS/macOS）
- [ ] Xray接続テスト成功（オプション）

---

## 🎯 次のステップ

1. ✅ 各クライアントに証明書を配布
2. ✅ VPN接続をテスト
3. ✅ 認証情報を安全に保管
4. ✅ 定期的なバックアップ

---

## 📚 詳細ドキュメント

完全なドキュメントは `README-v2.0.md` を参照してください。

---

**v2.0で快適なVPN生活を！** 🚀🔒

---

## 🆘 緊急時の連絡先

問題が発生した場合は以下を確認：

```bash
# システム全体の状態
systemctl status xray haproxy nginx wg-quick@wg0 strongswan-starter

# エラーログ収集
journalctl -xe > /root/error-log.txt
```
