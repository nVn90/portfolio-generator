#!/usr/bin/env sh
set -eu

EMAIL="${1:-}"
if [ -z "$EMAIL" ]; then
  echo "Usage: $0 <email-for-letsencrypt>"
  exit 1
fi

DOMAINS="music.scorpionshadow.io ragent.scorpionshadow.io portfolio.scorpionshadow.io"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

# 1. Start with HTTP-only config so Nginx can start before certificates exist
cp nginx/conf.d/sites.conf nginx/conf.d/sites.conf.https
cat > nginx/conf.d/sites.conf <<'EOF'
server {
    listen 80;
    listen [::]:80;
    server_name music.scorpionshadow.io ragent.scorpionshadow.io portfolio.scorpionshadow.io;

    location /.well-known/acme-challenge/ {
        root /var/www/certbot;
    }

    location / {
        return 200 "ACME bootstrap\n";
    }
}
EOF

docker compose up -d nginx

# 2. Issue one certificate per domain
for domain in $DOMAINS; do
  echo "Requesting certificate for ${domain}..."
  docker compose run --rm --entrypoint certbot certbot certonly \
    --webroot -w /var/www/certbot \
    --email "$EMAIL" \
    --agree-tos --no-eff-email \
    --non-interactive \
    --keep-until-expiring \
    -d "$domain"
done

# 3. Restore HTTPS config, test, reload, and start auto-renewal loop
mv nginx/conf.d/sites.conf.https nginx/conf.d/sites.conf
docker compose exec nginx nginx -t
docker compose exec nginx nginx -s reload
docker compose up -d certbot

echo "Nginx + Certbot bootstrap complete."
