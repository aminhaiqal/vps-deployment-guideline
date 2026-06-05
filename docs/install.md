# Install Guide: Deploy an App on a VPS With Open Source Infrastructure

> Your app works locally. This guide helps you get it running on a VPS with a low-memory, open-source, no vendor lock-in setup.

This guide is designed for small apps, AI-built MVPs, indie SaaS products, internal tools, and early production workloads.

The stack uses:

- Ubuntu Server 24.04 LTS
- Docker Engine
- Docker Compose
- Caddy as reverse proxy and HTTPS layer
- Grafana for dashboards
- Prometheus for metrics
- Loki for logs
- Node Exporter for VPS metrics

No Kubernetes. No managed platform requirement. No vendor-specific deployment flow.

---

## 0. Who This Is For

Use this guide if:

- Your app already works locally
- You want to deploy it on a VPS
- You want a simple production baseline
- You want logs, metrics, and dashboards
- You want to avoid platform lock-in
- You are comfortable running terminal commands

This guide is not meant for:

- Large-scale distributed systems
- High-availability multi-region production
- Enterprise compliance environments
- Apps with no working code yet

---

## 1. Recommended VPS Size

For a low-memory setup:

| Use Case | CPU | RAM | Disk |
|---|---:|---:|---:|
| Small static/frontend app | 1 vCPU | 1 GB | 20 GB |
| Small full-stack app | 1-2 vCPU | 2 GB | 30 GB |
| App + Grafana + Prometheus + Loki | 2 vCPU | 2-4 GB | 40 GB |

Minimum recommended for this full stack:

```text
2 vCPU
2 GB RAM
40 GB disk
Ubuntu Server 24.04 LTS
```

If your VPS has only 1 GB RAM, you can still test the stack, but you may need swap and stricter retention settings.

---

## 2. Local Testing Without a VPS

Before paying for a VPS, you can test the same setup inside a local Ubuntu VM.

Recommended tools:

- Multipass
- VirtualBox
- UTM
- Lima
- WSL2 for partial testing

Example using Multipass:

```bash
multipass launch 24.04 --name axelyn-vps --cpus 2 --memory 2G --disk 40G
multipass shell axelyn-vps
```

From here, treat the VM like a real VPS.

---

## 3. Initial Server Login

SSH into the server:

```bash
ssh root@YOUR_SERVER_IP
```

Update packages:

```bash
apt update && apt upgrade -y
```

Install useful base packages:

```bash
apt install -y ca-certificates curl gnupg git ufw fail2ban nano htop unzip
```

---

## 4. Create a Non-Root User

Replace `deploy` with your preferred username.

```bash
adduser deploy
usermod -aG sudo deploy
```

Copy your SSH key from root to the new user:

```bash
rsync --archive --chown=deploy:deploy ~/.ssh /home/deploy
```

Log out, then SSH as the new user:

```bash
ssh deploy@YOUR_SERVER_IP
```

---

## 5. Basic SSH Hardening

Open the SSH config:

```bash
sudo nano /etc/ssh/sshd_config
```

Recommended settings:

```text
PermitRootLogin no
PasswordAuthentication no
PubkeyAuthentication yes
```

Restart SSH:

```bash
sudo systemctl restart ssh
```

Keep your current SSH session open and test a new SSH session before closing it.

---

## 6. Firewall Setup

Allow SSH, HTTP, and HTTPS:

```bash
sudo ufw allow OpenSSH
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw enable
sudo ufw status
```

Expected result:

```text
22/tcp ALLOW
80/tcp ALLOW
443/tcp ALLOW
```

Do not expose Grafana, Prometheus, Loki, or app internals directly to the public internet unless you know exactly why.

---

## 7. Add Swap for Low-Memory VPS

For 1-2 GB RAM servers, add swap:

```bash
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

Make it persistent:

```bash
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
```

Tune swappiness:

```bash
echo 'vm.swappiness=10' | sudo tee -a /etc/sysctl.conf
sudo sysctl -p
```

Check memory:

```bash
free -h
```

---

## 8. Install Docker Engine

Install Docker using the official repository method:

```bash
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg
```

Add the Docker repository:

```bash
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
```

Install Docker:

```bash
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

Allow your user to run Docker:

```bash
sudo usermod -aG docker $USER
```

Log out and log back in, then test:

```bash
docker version
docker compose version
```

---

## 9. Create Project Structure

Create an application directory:

```bash
sudo mkdir -p /opt/axelyn-app
sudo chown -R $USER:$USER /opt/axelyn-app
cd /opt/axelyn-app
```

Create directories:

```bash
mkdir -p caddy prometheus loki grafana/provisioning/datasources app data backups
```

Recommended structure:

```text
/opt/axelyn-app
├── docker-compose.yml
├── .env
├── caddy/
│   └── Caddyfile
├── prometheus/
│   └── prometheus.yml
├── loki/
│   └── loki-config.yml
├── grafana/
│   └── provisioning/
│       └── datasources/
│           └── datasources.yml
├── app/
├── data/
└── backups/
```

---

## 10. Create Environment File

Create `.env`:

```bash
nano .env
```

Example:

```env
DOMAIN=example.com
GRAFANA_DOMAIN=grafana.example.com
APP_PORT=3000
GRAFANA_ADMIN_USER=admin
GRAFANA_ADMIN_PASSWORD=change-this-password
```

Never commit `.env` into Git.

---

## 11. Create Docker Compose File

Create `docker-compose.yml`:

```bash
nano docker-compose.yml
```

Paste this baseline:

```yaml
services:
  caddy:
    image: caddy:2-alpine
    container_name: caddy
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./caddy/Caddyfile:/etc/caddy/Caddyfile:ro
      - caddy_data:/data
      - caddy_config:/config
    depends_on:
      - app
      - grafana
    networks:
      - web

  app:
    image: nginx:alpine
    container_name: app
    restart: unless-stopped
    volumes:
      - ./app:/usr/share/nginx/html:ro
    networks:
      - web
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "3"

  grafana:
    image: grafana/grafana-oss:latest
    container_name: grafana
    restart: unless-stopped
    environment:
      - GF_SECURITY_ADMIN_USER=${GRAFANA_ADMIN_USER}
      - GF_SECURITY_ADMIN_PASSWORD=${GRAFANA_ADMIN_PASSWORD}
      - GF_USERS_ALLOW_SIGN_UP=false
    volumes:
      - grafana_data:/var/lib/grafana
      - ./grafana/provisioning:/etc/grafana/provisioning
    networks:
      - web
      - monitor
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "3"

  prometheus:
    image: prom/prometheus:latest
    container_name: prometheus
    restart: unless-stopped
    command:
      - "--config.file=/etc/prometheus/prometheus.yml"
      - "--storage.tsdb.path=/prometheus"
      - "--storage.tsdb.retention.time=7d"
      - "--storage.tsdb.retention.size=1GB"
    volumes:
      - ./prometheus/prometheus.yml:/etc/prometheus/prometheus.yml:ro
      - prometheus_data:/prometheus
    networks:
      - monitor
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "3"

  node-exporter:
    image: prom/node-exporter:latest
    container_name: node-exporter
    restart: unless-stopped
    command:
      - "--path.rootfs=/host"
    pid: host
    volumes:
      - "/:/host:ro,rslave"
    networks:
      - monitor
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "3"

  loki:
    image: grafana/loki:latest
    container_name: loki
    restart: unless-stopped
    command: -config.file=/etc/loki/loki-config.yml
    volumes:
      - ./loki/loki-config.yml:/etc/loki/loki-config.yml:ro
      - loki_data:/loki
    networks:
      - monitor
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "3"

  promtail:
    image: grafana/promtail:latest
    container_name: promtail
    restart: unless-stopped
    volumes:
      - /var/lib/docker/containers:/var/lib/docker/containers:ro
      - /var/run/docker.sock:/var/run/docker.sock:ro
    command: -config.file=/etc/promtail/config.yml
    configs:
      - source: promtail_config
        target: /etc/promtail/config.yml
    networks:
      - monitor
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "3"

configs:
  promtail_config:
    content: |
      server:
        http_listen_port: 9080
        grpc_listen_port: 0
      positions:
        filename: /tmp/positions.yaml
      clients:
        - url: http://loki:3100/loki/api/v1/push
      scrape_configs:
        - job_name: docker
          docker_sd_configs:
            - host: unix:///var/run/docker.sock
              refresh_interval: 5s
          relabel_configs:
            - source_labels: ['__meta_docker_container_name']
              target_label: 'container'
            - source_labels: ['__meta_docker_container_log_stream']
              target_label: 'stream'

networks:
  web:
  monitor:
    internal: true

volumes:
  caddy_data:
  caddy_config:
  grafana_data:
  prometheus_data:
  loki_data:
```

This example uses `nginx:alpine` as a placeholder app. Replace the `app` service with your real app later.

---

## 12. Create Caddyfile

Create `caddy/Caddyfile`:

```bash
nano caddy/Caddyfile
```

For real domain deployment:

```caddyfile
{$DOMAIN} {
    encode gzip zstd
    reverse_proxy app:80
}

{$GRAFANA_DOMAIN} {
    encode gzip zstd
    reverse_proxy grafana:3000
}
```

For local VM testing without real DNS:

```caddyfile
:80 {
    encode gzip zstd
    reverse_proxy app:80
}
```

Caddy automatically handles HTTPS for real public domains that point to your VPS.

---

## 13. Create Prometheus Config

Create `prometheus/prometheus.yml`:

```bash
nano prometheus/prometheus.yml
```

Paste:

```yaml
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: prometheus
    static_configs:
      - targets: ['prometheus:9090']

  - job_name: node-exporter
    static_configs:
      - targets: ['node-exporter:9100']
```

---

## 14. Create Loki Config

Create `loki/loki-config.yml`:

```bash
nano loki/loki-config.yml
```

Paste:

```yaml
auth_enabled: false

server:
  http_listen_port: 3100

common:
  path_prefix: /loki
  storage:
    filesystem:
      chunks_directory: /loki/chunks
      rules_directory: /loki/rules
  replication_factor: 1
  ring:
    kvstore:
      store: inmemory

schema_config:
  configs:
    - from: 2024-01-01
      store: tsdb
      object_store: filesystem
      schema: v13
      index:
        prefix: index_
        period: 24h

limits_config:
  retention_period: 168h
  ingestion_rate_mb: 4
  ingestion_burst_size_mb: 8

compactor:
  working_directory: /loki/compactor
  retention_enabled: true
  delete_request_store: filesystem
```

This keeps logs for 7 days to reduce disk usage.

---

## 15. Create Grafana Datasources

Create `grafana/provisioning/datasources/datasources.yml`:

```bash
nano grafana/provisioning/datasources/datasources.yml
```

Paste:

```yaml
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true

  - name: Loki
    type: loki
    access: proxy
    url: http://loki:3100
```

---

## 16. Add a Test App Page

Create a simple page:

```bash
cat > app/index.html <<'HTML'
<!doctype html>
<html>
  <head>
    <title>Axelyn VPS Deployment</title>
  </head>
  <body>
    <h1>App is live.</h1>
    <p>If you can see this, Caddy and Docker Compose are working.</p>
  </body>
</html>
HTML
```

---

## 17. Start the Stack

Run:

```bash
docker compose up -d
```

Check containers:

```bash
docker ps
```

Check logs:

```bash
docker compose logs -f
```

---

## 18. DNS Setup for Real VPS

At your DNS provider, create these records:

```text
A     example.com           YOUR_SERVER_IP
A     grafana.example.com   YOUR_SERVER_IP
```

Wait for DNS propagation.

Check DNS:

```bash
dig example.com
```

Then restart Caddy:

```bash
docker compose restart caddy
```

Open:

```text
https://example.com
https://grafana.example.com
```

---

## 19. Access Grafana

Open:

```text
https://grafana.example.com
```

Login using the credentials from `.env`:

```text
GRAFANA_ADMIN_USER
GRAFANA_ADMIN_PASSWORD
```

Check datasources:

- Prometheus should be available
- Loki should be available

Useful starter queries:

Prometheus:

```promql
up
```

Memory:

```promql
node_memory_MemAvailable_bytes
```

Disk:

```promql
node_filesystem_avail_bytes
```

Loki:

```logql
{container=~".*app.*"}
```

---

## 20. Replace Placeholder App With Your Real App

For a Node.js app, replace the `app` service with something like:

```yaml
  app:
    build: ./app
    container_name: app
    restart: unless-stopped
    environment:
      - NODE_ENV=production
      - PORT=3000
    expose:
      - "3000"
    networks:
      - web
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "3"
```

Then update Caddy:

```caddyfile
{$DOMAIN} {
    encode gzip zstd
    reverse_proxy app:3000
}
```

Rebuild:

```bash
docker compose up -d --build
```

---

## 21. Basic Backup Script

Create `backup.sh`:

```bash
nano backup.sh
```

Paste:

```bash
#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR="/opt/axelyn-app/backups"
DATE="$(date +%Y-%m-%d_%H-%M-%S)"

mkdir -p "$BACKUP_DIR"

tar -czf "$BACKUP_DIR/app-config-$DATE.tar.gz" \
  /opt/axelyn-app/docker-compose.yml \
  /opt/axelyn-app/.env \
  /opt/axelyn-app/caddy \
  /opt/axelyn-app/prometheus \
  /opt/axelyn-app/loki \
  /opt/axelyn-app/grafana

find "$BACKUP_DIR" -type f -mtime +14 -delete

echo "Backup completed: $BACKUP_DIR/app-config-$DATE.tar.gz"
```

Make it executable:

```bash
chmod +x backup.sh
```

Run it:

```bash
./backup.sh
```

Important: this backs up configuration only. If your app uses a database, create a separate database backup script.

---

## 22. Auto-Run Backup With Cron

Open crontab:

```bash
crontab -e
```

Add:

```cron
0 2 * * * /opt/axelyn-app/backup.sh >> /opt/axelyn-app/backups/backup.log 2>&1
```

This runs daily at 2 AM.

---

## 23. Common Operations

Restart everything:

```bash
docker compose restart
```

Restart one service:

```bash
docker compose restart app
```

Update images:

```bash
docker compose pull
docker compose up -d
```

View logs:

```bash
docker compose logs -f app
```

Check disk:

```bash
df -h
```

Check memory:

```bash
free -h
```

Check firewall:

```bash
sudo ufw status
```

---

## 24. Final Smoke Test

Before calling the setup complete, verify:

- App loads from domain
- HTTPS works
- Grafana loads
- Prometheus datasource works
- Loki datasource works
- App logs appear in Loki
- Server metrics appear in Prometheus
- Containers restart after reboot
- Backup script runs
- Firewall only exposes required ports

Test reboot:

```bash
sudo reboot
```

After reconnecting:

```bash
docker ps
```

If all services are back, your baseline setup is working.

---

## 25. Next Steps

After the baseline works, improve it with:

- Database backup and restore procedure
- Staging environment
- CI/CD deployment
- Error tracking
- Grafana alerting
- Security headers
- Rate limiting
- App-level health checks
- Off-server backups

---

## Need Help?

Axelyn helps AI-built apps and small SaaS products go from local/demo to production-ready.

Production setup includes:

- VPS deployment
- Docker Compose
- Reverse proxy
- SSL
- Monitoring
- Logs
- Backups
- Basic security hardening

You build the product. Axelyn handles the production part.
