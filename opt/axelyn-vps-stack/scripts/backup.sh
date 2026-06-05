#!/usr/bin/env bash
set -euo pipefail
BACKUP_DIR="/opt/backups/axelyn-vps-stack"
STAMP="$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"
cd /opt/axelyn-vps-stack

echo "Saving config files..."
tar -czf "$BACKUP_DIR/config-$STAMP.tar.gz" compose.yml .env caddy prometheus grafana loki scripts

echo "Saving Docker volumes..."
for volume in caddy_data grafana_data prometheus_data loki_data; do
  docker run --rm     -v axelyn-vps-stack_${volume}:/volume:ro     -v "$BACKUP_DIR":/backup     alpine tar -czf /backup/${volume}-$STAMP.tar.gz -C /volume .
done

echo "Backup created in $BACKUP_DIR"