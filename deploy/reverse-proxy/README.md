# Shared Nginx + Certbot Reverse Proxy

Replaces the `caddy` service inside `drive-music-player` so all apps share a standalone reverse proxy on ports `80` and `443`:

- `music.scorpionshadow.io` -> `server:3000` (`drive-music-player_app_net`)
- `ragent.scorpionshadow.io` -> `atlasrag:8000` (`atlasrag_atlasrag-net`)
- `portfolio.scorpionshadow.io` -> `portfolio-generator:8005` (`portfolio-net`)

## Cutover on the VPS (`88.222.241.72`)

1. Ensure the `portfolio-generator` container is running on `portfolio-net`:
   ```bash
   docker network inspect portfolio-net >/dev/null 2>&1 || docker network create portfolio-net
   # Deploy portfolio-generator via CI/CD or `docker compose up -d`
   ```
2. Copy this directory to `/opt/reverse-proxy` on the VPS and make the script executable:
   ```bash
   chmod +x /opt/reverse-proxy/init-certs.sh
   ```
3. Stop and remove the `caddy` service from `drive-music-player` to free ports `80`/`443`:
   ```bash
   cd /docker/drive-music-player
   docker compose stop caddy && docker compose rm -f caddy
   ```
   *(Also remove the `caddy` service from the `drive-music-player` repo's `docker-compose.yml` so future deploys don't try to re-bind ports `80`/`443`.)*
4. Bootstrap Nginx and Let's Encrypt certificates:
   ```bash
   cd /opt/reverse-proxy
   ./init-certs.sh you@example.com
   ```
5. Verify HTTPS on all three domains:
   ```bash
   curl -I https://music.scorpionshadow.io
   curl -I https://ragent.scorpionshadow.io
   curl -fsS https://portfolio.scorpionshadow.io/api/health
   ```
