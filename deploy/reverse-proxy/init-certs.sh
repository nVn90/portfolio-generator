#!/usr/bin/env sh
set -eu

EMAIL="${1:-}"
DOMAINS="music.scorpionshadow.io ragent.scorpionshadow.io portfolio.scorpionshadow.io"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

# Validate compose file before touching running services
docker compose config -q

restore_https_conf() {
  if [ -f nginx/conf.d/sites.conf.https ]; then
    mv nginx/conf.d/sites.conf.https nginx/conf.d/sites.conf
  fi
}
trap restore_https_conf EXIT

# 1. Start with HTTP-only config so Nginx can start before certificates exist
cp nginx/conf.d/sites.conf nginx/conf.d/sites.conf.https
cat > nginx/conf.d/sites.conf <<'EOF'
server {
    listen 80;
    server_name music.scorpionshadow.io ragent.scorpionshadow.io portfolio.scorpionshadow.io;

    location /.well-known/acme-challenge/ {
        root /var/www/certbot;
    }

    location / {
        return 200 "ACME bootstrap\n";
    }
}
EOF

docker compose up -d --force-recreate nginx
sleep 2

# 2. Issue one certificate per domain
for domain in $DOMAINS; do
  echo "Requesting certificate for ${domain}..."
  if [ -n "$EMAIL" ]; then
    docker compose run --rm --entrypoint certbot certbot certonly \
      --webroot -w /var/www/certbot \
      --email "$EMAIL" \
      --agree-tos --no-eff-email \
      --non-interactive \
      --keep-until-expiring \
      -d "$domain"
  else
    docker compose run --rm --entrypoint certbot certbot certonly \
      --webroot -w /var/www/certbot \
      --register-unsafely-without-email \
      --agree-tos \
      --non-interactive \
      --keep-until-expiring \
      -d "$domain"
  fi
done

# 3. Restore HTTPS config, test, reload, and start auto-renewal loop
restore_https_conf
trap - EXIT
docker compose exec -T nginx nginx -t
docker compose exec -T nginx nginx -s reload
docker compose up -d certbot

echo "Nginx + Certbot bootstrap complete."
