#!/bin/bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

# Asegurar que PM2 quede SIEMPRE en /root (evita que se guarde en /home/packer)
export HOME=/root
export PM2_HOME=/root/.pm2

retry() {
  local n=0
  until "$@"; do
    n=$((n+1))
    if [ $n -ge 6 ]; then
      echo "❌ Falló tras $n intentos: $*"
      return 1
    fi
    echo "⚠️ Reintentando ($n/6): $*"
    sleep 5
  done
}

fix_sources_if_needed() {
  # Si nginx no aparece en apt-cache, reescribimos sources.list a los mirrors estándar
  if apt-cache show nginx >/dev/null 2>&1; then
    return 0
  fi

  echo "⚠️ nginx no aparece en apt-cache. Reconfigurando /etc/apt/sources.list..."
  cat > /etc/apt/sources.list <<'EOF'
deb http://archive.ubuntu.com/ubuntu jammy main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu jammy-updates main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu jammy-backports main restricted universe multiverse
deb http://security.ubuntu.com/ubuntu jammy-security main restricted universe multiverse
EOF
}

echo "🔄 apt update (con retries)..."
rm -rf /var/lib/apt/lists/* || true
retry apt-get update -y

fix_sources_if_needed
retry apt-get update -y

echo "📦 Instalando nginx + dependencias..."
retry apt-get install -y nginx curl ca-certificates gnupg

echo "🟢 Instalando Node.js 20..."
retry bash -c "curl -fsSL https://deb.nodesource.com/setup_20.x | bash -"
retry apt-get install -y nodejs

echo "📁 App Node..."
mkdir -p /var/www/myapp
cat > /var/www/myapp/app.js <<'EOF'
const http = require('http');
const server = http.createServer((req, res) => {
  res.writeHead(200, {'Content-Type': 'text/plain'});
  res.end('Hola Profesor! App Node.js desplegada con Packer en Azure y GCP');
});
server.listen(3000, '127.0.0.1');
EOF

echo "⚙️ PM2..."
npm install -g pm2
pm2 start /var/www/myapp/app.js --name myapp
pm2 startup systemd -u root --hp /root
pm2 save --force

echo "🌐 Nginx reverse proxy..."
rm -f /etc/nginx/sites-enabled/default

cat > /etc/nginx/sites-available/myapp <<'EOF'
server {
  listen 80;
  location / {
    proxy_pass http://127.0.0.1:3000;
    proxy_http_version 1.1;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection 'upgrade';
    proxy_set_header Host $host;
    proxy_cache_bypass $http_upgrade;
  }
}
EOF

ln -sf /etc/nginx/sites-available/myapp /etc/nginx/sites-enabled/myapp

nginx -t
systemctl enable nginx
systemctl restart nginx

echo "✅ Imagen lista (Node+PM2+Nginx)"
