#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}=== VPN証明書配布Webサーバー セットアップ ===${NC}"
echo ""

# 変数
DOMAIN="allvpn.shogun.works"
CERT_DOMAIN="certs.${DOMAIN}"
WEB_USER="vpnuser"
WEB_ROOT="/var/www/vpn-certs"

# IPv4アドレス取得
SERVER_IP=$(curl -4 -s ifconfig.me 2>/dev/null || curl -4 -s icanhazip.com 2>/dev/null)

echo "証明書配布サイト: https://${CERT_DOMAIN}"
echo "サーバーIP: ${SERVER_IP}"
echo ""

# パスワード生成または入力
echo -e "${YELLOW}Basic認証のパスワードを設定します${NC}"
read -p "自動生成しますか? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    WEB_PASSWORD=$(openssl rand -base64 16)
    echo "生成されたパスワード: ${WEB_PASSWORD}"
else
    echo "パスワードを入力してください:"
    read -s WEB_PASSWORD
    echo
fi

# ============================================================
# Nginxインストール（まだの場合）
# ============================================================
if ! command -v nginx &> /dev/null; then
    echo "Nginxをインストール中..."
    apt install -y nginx apache2-utils
else
    echo "Nginxは既にインストールされています"
    apt install -y apache2-utils
fi

# ============================================================
# Basic認証設定
# ============================================================
echo ""
echo -e "${GREEN}[1/5] Basic認証を設定中...${NC}"

# .htpasswdファイル作成
mkdir -p /etc/nginx/auth
htpasswd -bc /etc/nginx/auth/.htpasswd "${WEB_USER}" "${WEB_PASSWORD}"
chmod 640 /etc/nginx/auth/.htpasswd
chown root:www-data /etc/nginx/auth/.htpasswd

echo -e "${GREEN}✓ Basic認証設定完了${NC}"
echo "  ユーザー名: ${WEB_USER}"
echo "  パスワード: ${WEB_PASSWORD}"

# ============================================================
# Webルートディレクトリの準備
# ============================================================
echo ""
echo -e "${GREEN}[2/5] Webディレクトリを準備中...${NC}"

mkdir -p "${WEB_ROOT}"
chmod 755 "${WEB_ROOT}"

# AlgoVPN証明書をコピー
if [ -d "/opt/algo/configs" ]; then
    echo "AlgoVPN証明書をコピー中..."
    
    # 各サーバーIPのディレクトリを探す
    for config_dir in /opt/algo/configs/*; do
        if [ -d "$config_dir" ]; then
            SERVER_CONFIG_DIR=$(basename "$config_dir")
            echo "  ${SERVER_CONFIG_DIR} から証明書をコピー..."
            
            # 証明書をWebルートにコピー
            cp -r "$config_dir" "${WEB_ROOT}/"
            
            # ディレクトリ内のファイルを確認
            echo "    コピーされたファイル:"
            find "${WEB_ROOT}/${SERVER_CONFIG_DIR}" -type f | head -10
        fi
    done
else
    echo -e "${YELLOW}警告: /opt/algo/configs が見つかりません${NC}"
    echo "AlgoVPNをまだ実行していない場合は、先に実行してください"
fi

# Xray認証情報もコピー
if [ -f "/root/vpn-credentials.txt" ]; then
    echo "Xray認証情報をコピー中..."
    cp /root/vpn-credentials.txt "${WEB_ROOT}/"
fi

# 権限設定
chown -R www-data:www-data "${WEB_ROOT}"
find "${WEB_ROOT}" -type d -exec chmod 755 {} \;
find "${WEB_ROOT}" -type f -exec chmod 644 {} \;

# ============================================================
# インデックスページの作成
# ============================================================
echo ""
echo -e "${GREEN}[3/5] インデックスページを作成中...${NC}"

cat > "${WEB_ROOT}/index.html" << 'HTMLEOF'
<!DOCTYPE html>
<html lang="ja">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>VPN証明書配布センター</title>
    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }
        
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', 'Helvetica', 'Arial', sans-serif;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            min-height: 100vh;
            padding: 20px;
        }
        
        .container {
            max-width: 1200px;
            margin: 0 auto;
            background: white;
            border-radius: 20px;
            box-shadow: 0 20px 60px rgba(0,0,0,0.3);
            overflow: hidden;
        }
        
        .header {
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
            padding: 40px;
            text-align: center;
        }
        
        .header h1 {
            font-size: 2.5em;
            margin-bottom: 10px;
        }
        
        .header p {
            font-size: 1.1em;
            opacity: 0.9;
        }
        
        .content {
            padding: 40px;
        }
        
        .section {
            margin-bottom: 40px;
        }
        
        .section h2 {
            color: #667eea;
            font-size: 1.8em;
            margin-bottom: 20px;
            padding-bottom: 10px;
            border-bottom: 2px solid #f0f0f0;
        }
        
        .file-list {
            display: grid;
            grid-template-columns: repeat(auto-fill, minmax(250px, 1fr));
            gap: 15px;
            margin-top: 20px;
        }
        
        .file-item {
            background: #f8f9fa;
            border: 2px solid #e9ecef;
            border-radius: 10px;
            padding: 15px;
            transition: all 0.3s;
            text-decoration: none;
            color: #333;
            display: block;
        }
        
        .file-item:hover {
            transform: translateY(-2px);
            box-shadow: 0 5px 15px rgba(0,0,0,0.1);
            border-color: #667eea;
        }
        
        .file-icon {
            font-size: 2em;
            margin-bottom: 10px;
        }
        
        .file-name {
            font-weight: 600;
            margin-bottom: 5px;
            word-break: break-all;
        }
        
        .file-type {
            font-size: 0.85em;
            color: #6c757d;
        }
        
        .protocol-card {
            background: #f8f9fa;
            border-left: 4px solid #667eea;
            padding: 20px;
            margin-bottom: 20px;
            border-radius: 5px;
        }
        
        .protocol-card h3 {
            color: #667eea;
            margin-bottom: 10px;
        }
        
        .protocol-card ul {
            margin-left: 20px;
            margin-top: 10px;
        }
        
        .protocol-card li {
            margin: 5px 0;
        }
        
        .download-btn {
            display: inline-block;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
            padding: 12px 30px;
            border-radius: 25px;
            text-decoration: none;
            font-weight: 600;
            transition: all 0.3s;
            margin: 5px;
        }
        
        .download-btn:hover {
            transform: translateY(-2px);
            box-shadow: 0 5px 15px rgba(102, 126, 234, 0.4);
        }
        
        .info-box {
            background: #fff3cd;
            border: 1px solid #ffc107;
            border-radius: 5px;
            padding: 15px;
            margin: 20px 0;
        }
        
        .info-box strong {
            color: #856404;
        }
        
        footer {
            background: #f8f9fa;
            text-align: center;
            padding: 20px;
            color: #6c757d;
            font-size: 0.9em;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🔐 VPN証明書配布センター</h1>
            <p>安全なVPN接続のための証明書とクライアント設定</p>
        </div>
        
        <div class="content">
            <!-- VPNプロトコル一覧 -->
            <div class="section">
                <h2>📡 利用可能なVPNプロトコル</h2>
                
                <div class="protocol-card">
                    <h3>🚀 WireGuard (推奨)</h3>
                    <p><strong>用途:</strong> 日常使用、モバイル環境</p>
                    <ul>
                        <li>最高速・軽量</li>
                        <li>自動再接続対応</li>
                        <li>バッテリー効率が良い</li>
                    </ul>
                </div>
                
                <div class="protocol-card">
                    <h3>🍎 IKEv2/IPsec</h3>
                    <p><strong>用途:</strong> iOS/macOS標準</p>
                    <ul>
                        <li>Apple製品で標準サポート</li>
                        <li>高い安定性</li>
                        <li>企業環境に最適</li>
                    </ul>
                </div>
                
                <div class="protocol-card">
                    <h3>🌐 VLESS/Trojan (Xray)</h3>
                    <p><strong>用途:</strong> 検閲回避</p>
                    <ul>
                        <li>TLS偽装で検出困難</li>
                        <li>高速なXTLS-Vision</li>
                        <li>厳しい検閲環境に対応</li>
                    </ul>
                </div>
            </div>
            
            <!-- ダウンロードセクション -->
            <div class="section">
                <h2>📥 証明書・設定ファイル</h2>
                
                <div class="info-box">
                    <strong>⚠️ 注意:</strong> 証明書ファイルは機密情報です。第三者と共有しないでください。
                </div>
                
                <div id="fileList" class="file-list">
                    <!-- JavaScriptで動的生成 -->
                </div>
            </div>
            
            <!-- 接続方法 -->
            <div class="section">
                <h2>📱 クライアントアプリ</h2>
                
                <h3>WireGuard</h3>
                <a href="https://www.wireguard.com/install/" class="download-btn" target="_blank">
                    iOS/Android/Windows/macOS/Linux
                </a>
                
                <h3 style="margin-top: 20px;">Xray</h3>
                <a href="https://github.com/2dust/v2rayNG/releases" class="download-btn" target="_blank">
                    v2rayNG (Android)
                </a>
                <a href="https://apps.apple.com/app/shadowrocket/id932747118" class="download-btn" target="_blank">
                    Shadowrocket (iOS)
                </a>
                <a href="https://github.com/Qv2ray/Qv2ray/releases" class="download-btn" target="_blank">
                    Qv2ray (Desktop)
                </a>
            </div>
            
            <!-- 接続手順 -->
            <div class="section">
                <h2>🔧 接続手順</h2>
                
                <h3>WireGuard (推奨)</h3>
                <ol style="margin-left: 20px; margin-top: 10px;">
                    <li>WireGuardアプリをインストール</li>
                    <li><code>user##.conf</code>ファイルをダウンロード</li>
                    <li>アプリで「トンネルをファイルから追加」を選択</li>
                    <li>.confファイルをインポート</li>
                    <li>接続ボタンをタップ</li>
                </ol>
                
                <h3 style="margin-top: 20px;">IKEv2 (iOS/macOS)</h3>
                <ol style="margin-left: 20px; margin-top: 10px;">
                    <li><code>user##.mobileconfig</code>をダウンロード</li>
                    <li>ファイルをメール/AirDropで転送</li>
                    <li>「プロファイルをインストール」をタップ</li>
                    <li>設定 → VPN → 接続</li>
                </ol>
                
                <h3 style="margin-top: 20px;">VLESS/Trojan</h3>
                <ol style="margin-left: 20px; margin-top: 10px;">
                    <li>v2rayNG/Shadowrocketをインストール</li>
                    <li><code>vpn-credentials.txt</code>から接続情報を確認</li>
                    <li>手動でサーバー情報を入力</li>
                    <li>接続テスト</li>
                </ol>
            </div>
        </div>
        
        <footer>
            <p>🔒 このページはBasic認証で保護されています</p>
            <p>© 2025 VPN Certificate Distribution Center</p>
        </footer>
    </div>
    
    <script>
        // ファイルリストを動的に生成
        async function loadFiles() {
            const fileList = document.getElementById('fileList');
            
            try {
                // 現在のディレクトリ構造を取得（簡易版）
                // 実際の実装ではAPIエンドポイントから取得
                const files = [
                    { name: 'vpn-credentials.txt', type: 'テキスト', icon: '📄' },
                ];
                
                // ユーザーごとの証明書（例）
                for (let i = 1; i <= 30; i++) {
                    const userNum = String(i).padStart(2, '0');
                    files.push(
                        { name: `user${userNum}.conf`, type: 'WireGuard設定', icon: '🔧' },
                        { name: `user${userNum}.mobileconfig`, type: 'iOS/macOS設定', icon: '📱' }
                    );
                }
                
                files.forEach(file => {
                    const fileItem = document.createElement('a');
                    fileItem.className = 'file-item';
                    fileItem.href = file.name;
                    fileItem.download = file.name;
                    
                    fileItem.innerHTML = `
                        <div class="file-icon">${file.icon}</div>
                        <div class="file-name">${file.name}</div>
                        <div class="file-type">${file.type}</div>
                    `;
                    
                    fileList.appendChild(fileItem);
                });
            } catch (error) {
                fileList.innerHTML = '<p>ファイル一覧の読み込みに失敗しました</p>';
            }
        }
        
        // ページ読み込み時に実行
        document.addEventListener('DOMContentLoaded', loadFiles);
    </script>
</body>
</html>
HTMLEOF

chown www-data:www-data "${WEB_ROOT}/index.html"

echo -e "${GREEN}✓ インデックスページ作成完了${NC}"

# ============================================================
# SSL証明書取得（サブドメイン用）
# ============================================================
echo ""
echo -e "${GREEN}[4/5] SSL証明書を取得中...${NC}"

# DNS確認
echo "DNS設定を確認してください:"
echo "  A: ${CERT_DOMAIN} → ${SERVER_IP}"
echo ""

read -p "DNSレコードは設定済みですか? (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}DNSレコードを設定してから再実行してください${NC}"
    exit 1
fi

# 既存サービスを一時停止
systemctl stop nginx 2>/dev/null || true

# 証明書取得
if [ ! -d "/etc/letsencrypt/live/${CERT_DOMAIN}" ]; then
    certbot certonly --standalone --agree-tos --non-interactive \
        --email admin@${DOMAIN} \
        -d ${CERT_DOMAIN} || {
        echo -e "${RED}証明書取得に失敗しました${NC}"
        echo "手動で取得してください:"
        echo "  certbot certonly --standalone -d ${CERT_DOMAIN}"
        systemctl start nginx
        exit 1
    }
    echo -e "${GREEN}✓ SSL証明書取得完了${NC}"
else
    echo -e "${YELLOW}証明書は既に存在します${NC}"
fi

# ============================================================
# Nginx設定
# ============================================================
echo ""
echo -e "${GREEN}[5/5] Nginx設定を作成中...${NC}"

cat > /etc/nginx/sites-available/vpn-certs << NGINXEOF
server {
    listen 80;
    server_name ${CERT_DOMAIN};
    
    # HTTPSにリダイレクト
    return 301 https://\$server_name\$request_uri;
}

server {
    listen 443 ssl http2;
    server_name ${CERT_DOMAIN};
    
    # SSL証明書
    ssl_certificate /etc/letsencrypt/live/${CERT_DOMAIN}/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/${CERT_DOMAIN}/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;
    ssl_prefer_server_ciphers on;
    
    # Basic認証
    auth_basic "VPN Certificate Distribution";
    auth_basic_user_file /etc/nginx/auth/.htpasswd;
    
    # ドキュメントルート
    root ${WEB_ROOT};
    index index.html;
    
    # ログ
    access_log /var/log/nginx/vpn-certs-access.log;
    error_log /var/log/nginx/vpn-certs-error.log;
    
    # セキュリティヘッダー
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    
    # ディレクトリリスティング有効化（証明書一覧表示）
    location / {
        try_files \$uri \$uri/ =404;
        autoindex on;
        autoindex_exact_size off;
        autoindex_localtime on;
    }
    
    # .htpasswdファイルへのアクセス禁止
    location ~ /\.ht {
        deny all;
    }
    
    # 隠しファイルへのアクセス禁止
    location ~ /\. {
        deny all;
    }
}
NGINXEOF

# サイトを有効化
ln -sf /etc/nginx/sites-available/vpn-certs /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default

# Nginx設定テスト
nginx -t || {
    echo -e "${RED}Nginx設定にエラーがあります${NC}"
    exit 1
}

# Nginx再起動
systemctl restart nginx
systemctl enable nginx

echo -e "${GREEN}✓ Nginx設定完了${NC}"

# ============================================================
# 完了メッセージ
# ============================================================
echo ""
echo -e "${GREEN}=====================================${NC}"
echo -e "${GREEN}証明書配布Webサーバー セットアップ完了${NC}"
echo -e "${GREEN}=====================================${NC}"
echo ""
echo -e "${YELLOW}アクセス情報:${NC}"
echo "  URL: https://${CERT_DOMAIN}"
echo "  ユーザー名: ${WEB_USER}"
echo "  パスワード: ${WEB_PASSWORD}"
echo ""
echo -e "${YELLOW}証明書の場所:${NC}"
echo "  ${WEB_ROOT}"
echo ""
echo -e "${YELLOW}認証情報の保存:${NC}"
cat > /root/web-distribution-credentials.txt << EOF
=== VPN証明書配布サイト 認証情報 ===
URL: https://${CERT_DOMAIN}
ユーザー名: ${WEB_USER}
パスワード: ${WEB_PASSWORD}

設定ファイル: /etc/nginx/sites-available/vpn-certs
証明書ディレクトリ: ${WEB_ROOT}

Basic認証ファイル: /etc/nginx/auth/.htpasswd
EOF
echo "  /root/web-distribution-credentials.txt"
echo ""
echo -e "${YELLOW}次のステップ:${NC}"
echo "  1. ブラウザでhttps://${CERT_DOMAIN} にアクセス"
echo "  2. Basic認証でログイン"
echo "  3. 必要な証明書をダウンロード"
echo ""
