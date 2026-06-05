# Axelyn Open Source VPS Deployment Guide

Practical VPS deployment baseline for small production apps, AI-built MVPs, indie SaaS products, internal tools, and early production workloads.

This repository turns the Axelyn VPS deployment guide into a file-based starter stack. It is intentionally boring: one Linux server, Docker Compose, Caddy as the public reverse proxy, and an open-source observability stack. The goal is not hyperscale. The goal is to make an app live, inspectable, recoverable, and portable without locking the project to one hosting platform.

## What This Provides

- A Docker Compose stack for a single VPS.
- Caddy for automatic HTTPS and reverse proxying.
- Grafana for dashboards and log exploration.
- Prometheus and Node Exporter for server metrics.
- Loki for short-retention application logs.
- A small sample Node app with `/` and `/health` routes.
- Deployment and backup scripts for repeatable operations.
- Install, production readiness, and troubleshooting documentation.

## Stack

| Layer | Tool | Purpose |
| --- | --- | --- |
| OS | Ubuntu 24.04 LTS or Debian 12 | Stable Linux VPS baseline |
| Runtime | Docker Engine + Docker Compose | Reproducible app and service runtime |
| Reverse proxy | Caddy | Public HTTP/HTTPS entrypoint with automatic TLS |
| App | Replaceable sample Node container | Placeholder app service for your real project |
| Metrics | Prometheus + Node Exporter | VPS and service metrics |
| Logs | Loki | Centralized app logs with 7 day retention |
| Dashboards | Grafana OSS | Metrics dashboards and Loki Explore |

## Recommended VPS

Minimum for the full stack:

```text
2 vCPU
2 GB RAM
40 GB SSD
Ubuntu Server 24.04 LTS
Public IPv4
```

The guide can be tested on smaller machines, but 1 GB RAM deployments should use swap and short log/metric retention. Avoid heavy databases, LLM inference, and large log volume on tiny VPS instances.

## Repository Layout

```text
.
+-- Axelyn_Open_Source_VPS_Deployment_Guide.pdf
+-- docs/
|   +-- install.md
|   +-- production-checklist.md
|   +-- troubleshooting.md
+-- opt/
    +-- axelyn-vps-stack/
        +-- compose.yml
        +-- app/
        |   +-- Dockerfile
        +-- caddy/
        |   +-- Caddyfile
        +-- grafana/
        |   +-- provisioning/datasources/datasources.yml
        +-- loki/
        |   +-- loki-config.yml
        +-- prometheus/
        |   +-- prometheus.yml
        +-- scripts/
            +-- backup.sh
            +-- deploy.sh
            +-- restore-notes.md
```

The stack is designed to live at:

```text
/opt/axelyn-vps-stack
```

The scripts currently assume that path.

## Quick Start

Follow the full install guide in [docs/install.md](docs/install.md) for server hardening, firewall setup, Docker installation, DNS, and first deployment. The short version is:

1. Prepare a VPS with Ubuntu 24.04 LTS or Debian 12.
2. Create a non-root sudo deploy user.
3. Disable root SSH login and password SSH login.
4. Open only SSH, HTTP, and HTTPS through the firewall.
5. Install Docker Engine and the Docker Compose plugin.
6. Point your app and Grafana DNS records to the VPS.
7. Copy this stack to `/opt/axelyn-vps-stack`.
8. Create `/opt/axelyn-vps-stack/.env`.
9. Install the Loki Docker logging driver.
10. Deploy with Docker Compose.

Example copy step from a checked-out repository:

```bash
sudo mkdir -p /opt/axelyn-vps-stack
sudo cp -a opt/axelyn-vps-stack/. /opt/axelyn-vps-stack/
sudo chown -R "$USER:$USER" /opt/axelyn-vps-stack
cd /opt/axelyn-vps-stack
```

## Environment Variables

Create `/opt/axelyn-vps-stack/.env`:

```env
ADMIN_EMAIL=admin@example.com
APP_DOMAIN=app.example.com
APP_PORT=3000
GRAFANA_DOMAIN=grafana.example.com
GRAFANA_ADMIN_USER=admin
GRAFANA_ADMIN_PASSWORD=change-this-grafana-password
GRAFANA_BASIC_AUTH_HASH='replace-with-generated-caddy-password-hash'
```

Generate the Caddy basic auth hash:

```bash
docker run --rm caddy:2-alpine caddy hash-password --plaintext 'change-this-basic-auth-password'
```

Use the generated hash as `GRAFANA_BASIC_AUTH_HASH` and keep it wrapped in single quotes because Caddy hashes contain `$` characters. The Caddy basic auth username is `admin` unless you edit [opt/axelyn-vps-stack/caddy/Caddyfile](opt/axelyn-vps-stack/caddy/Caddyfile). Grafana is protected twice: first by Caddy basic auth, then by Grafana's own login.

Never commit `.env`.

## Loki Docker Logging Driver

The `app` service uses the Loki Docker logging driver:

```yaml
logging:
  driver: loki
```

Install it on the VPS before starting the stack:

```bash
docker plugin install grafana/loki-docker-driver:latest --alias loki --grant-all-permissions
```

## Deploy

From the stack directory:

```bash
cd /opt/axelyn-vps-stack
docker compose -f compose.yml up -d --build
```

Or use the included script:

```bash
/opt/axelyn-vps-stack/scripts/deploy.sh
```

Check status:

```bash
docker compose -f compose.yml ps
```

Open:

```text
https://app.example.com
https://grafana.example.com
```

## Replace the Sample App

The sample app in [opt/axelyn-vps-stack/app/Dockerfile](opt/axelyn-vps-stack/app/Dockerfile) is only a placeholder. Replace the `app` build context with your real app while keeping the same deployment contract:

- The app listens on `0.0.0.0`.
- The internal port matches `APP_PORT`.
- The app has a health endpoint if possible.
- The app is reachable by Caddy as `app:${APP_PORT}`.
- Secrets are supplied through `.env` or another secure secret source.

After replacing the app:

```bash
cd /opt/axelyn-vps-stack
docker compose -f compose.yml up -d --build app
docker compose -f compose.yml logs --tail=100 app
```

## Operations

Common commands:

```bash
cd /opt/axelyn-vps-stack
docker compose -f compose.yml ps
docker compose -f compose.yml logs -f app
docker compose -f compose.yml logs -f caddy
docker compose -f compose.yml restart app
docker compose -f compose.yml up -d --build
```

System checks:

```bash
free -h
df -h
docker stats
sudo ufw status verbose
```

Starter Grafana queries:

```promql
up
node_memory_MemAvailable_bytes
node_filesystem_avail_bytes
```

Starter Loki query:

```logql
{container=~".*app.*"}
```

## Backups

Run the included backup script:

```bash
/opt/axelyn-vps-stack/scripts/backup.sh
```

It saves stack configuration and Docker volumes to:

```text
/opt/backups/axelyn-vps-stack
```

This baseline backs up the stack's configuration and observability volumes. If your real app uses a database, object storage, user uploads, or other state, add separate backup and restore steps for that data. A backup that has not been restored at least once is not production protection yet.

## Security Baseline

Before real users depend on the app:

- Use SSH keys only.
- Disable root SSH login.
- Disable password SSH login.
- Keep only ports 22, 80, and 443 public.
- Keep Prometheus, Loki, databases, Redis, and Docker socket off the public internet.
- Protect Grafana with strong credentials.
- Keep `.env` out of Git.
- Use HTTPS through Caddy.
- Configure database backups if the app has persistent data.
- Verify the stack survives `sudo reboot`.

Use [docs/production-checklist.md](docs/production-checklist.md) before launch.

## Troubleshooting

Start here when something breaks:

```text
1. Is DNS pointing to the server?
2. Is the server reachable?
3. Are ports 80 and 443 open?
4. Are containers running?
5. Is Caddy routing correctly?
6. Is the app healthy inside Docker?
7. Are logs showing errors?
8. Are disk, memory, or CPU exhausted?
```

See [docs/troubleshooting.md](docs/troubleshooting.md) for the full playbook.

## Documentation

- [PDF guide](Axelyn_Open_Source_VPS_Deployment_Guide.pdf): original Axelyn open-source VPS deployment guide.
- [Install guide](docs/install.md): full server setup and deployment walkthrough.
- [Production checklist](docs/production-checklist.md): readiness checks before users rely on the app.
- [Troubleshooting guide](docs/troubleshooting.md): operational diagnosis for DNS, Caddy, Docker, Grafana, Prometheus, Loki, memory, and disk issues.

## Philosophy

This starter is built around simple, portable infrastructure:

- Standard Linux server.
- Plain files committed to Git.
- Docker Compose instead of Kubernetes.
- Caddy instead of a managed load balancer.
- Grafana, Prometheus, Loki, and Node Exporter instead of proprietary agents.
- Backup and restore habits before scale work.

It is production enough for early users when configured carefully, monitored, backed up, and documented.
