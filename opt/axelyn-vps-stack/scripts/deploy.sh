#!/usr/bin/env bash
set -euo pipefail
cd /opt/axelyn-vps-stack

echo "Pulling latest images..."
docker compose pull || true

echo "Building and restarting stack..."
docker compose up -d --build --remove-orphans

echo "Pruning unused Docker objects..."
docker image prune -f

echo "Current status:"
docker compose ps