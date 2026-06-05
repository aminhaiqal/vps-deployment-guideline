# Troubleshooting Guide: VPS App Deployment

> Your app is live until it is not. This guide helps you find the problem without guessing.

This troubleshooting guide is for the Axelyn open-source VPS deployment stack:

- Docker Compose
- Caddy
- Grafana
- Prometheus
- Loki
- Node Exporter
- Ubuntu VPS

Use this when something breaks, deploys incorrectly, fails after reboot, or works locally but not in production.

---

## 0. First Rule: Do Not Guess

When production breaks, check in this order:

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

Most issues are caused by:

- Wrong DNS
- Wrong environment variables
- Wrong container port
- App crashing on startup
- Firewall blocking traffic
- Disk full
- Memory exhausted
- Caddy cannot get HTTPS certificate

---

## 1. Quick Health Check Commands

Run these first:

```bash
cd /opt/axelyn-app
```

Check containers:

```bash
docker ps
```

Check all containers including stopped ones:

```bash
docker ps -a
```

Check logs:

```bash
docker compose logs --tail=100
```

Check app logs:

```bash
docker compose logs --tail=100 app
```

Check Caddy logs:

```bash
docker compose logs --tail=100 caddy
```

Check system resources:

```bash
free -h
df -h
uptime
```

Check firewall:

```bash
sudo ufw status
```

---

## 2. Problem: Domain Does Not Load

Symptoms:

- Browser says site cannot be reached
- DNS error
- Connection timeout
- Domain goes to the wrong server

Check DNS:

```bash
dig yourdomain.com
```

Expected result:

```text
yourdomain.com -> YOUR_SERVER_IP
```

Also check:

```bash
ping yourdomain.com
```

If DNS is wrong:

- Fix your A record
- Remove conflicting AAAA records if you are not using IPv6
- Wait for DNS propagation

Required DNS records:

```text
A     yourdomain.com           YOUR_SERVER_IP
A     grafana.yourdomain.com   YOUR_SERVER_IP
```

---

## 3. Problem: Server Is Not Reachable

Check if the server responds:

```bash
ping YOUR_SERVER_IP
```

Check SSH:

```bash
ssh deploy@YOUR_SERVER_IP
```

If SSH fails:

- Check VPS provider console
- Confirm server is running
- Confirm firewall did not block port 22
- Confirm your SSH key is correct
- Use provider rescue console if needed

Check UFW:

```bash
sudo ufw status numbered
```

Expected open ports:

```text
22/tcp
80/tcp
443/tcp
```

---

## 4. Problem: HTTP Works but HTTPS Does Not

Symptoms:

- HTTP loads but HTTPS fails
- Browser certificate warning
- Caddy logs show certificate errors

Check Caddy logs:

```bash
docker compose logs -f caddy
```

Common causes:

- DNS does not point to this VPS
- Port 80 is blocked
- Port 443 is blocked
- Domain in Caddyfile is wrong
- Too many failed certificate attempts

Check ports:

```bash
sudo ufw status
```

Make sure these exist:

```bash
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
```

Check Caddyfile:

```bash
cat caddy/Caddyfile
```

Make sure the domain exactly matches your DNS.

Restart Caddy:

```bash
docker compose restart caddy
```

---

## 5. Problem: Caddy Shows Bad Gateway

Symptoms:

- Browser shows `502 Bad Gateway`
- Caddy is running
- App is not reachable behind Caddy

Check app container:

```bash
docker ps | grep app
```

Check app logs:

```bash
docker compose logs -f app
```

Check Caddy route:

```bash
cat caddy/Caddyfile
```

If your app listens on port `3000`, Caddy should use:

```caddyfile
reverse_proxy app:3000
```

If your app listens on port `80`, Caddy should use:

```caddyfile
reverse_proxy app:80
```

The most common mistake is routing to the wrong internal container port.

Test inside the Docker network:

```bash
docker compose exec caddy wget -qO- http://app:3000
```

If this fails, the app is not reachable from Caddy.

---

## 6. Problem: App Works Locally but Fails in Production

Symptoms:

- Local works
- Production crashes
- Build succeeds but runtime fails
- API requests fail

Check app logs:

```bash
docker compose logs --tail=200 app
```

Common causes:

- Missing environment variables
- Wrong database URL
- App binds to `localhost` instead of `0.0.0.0`
- Wrong production build command
- Missing migration
- Missing API keys
- Node/Python version mismatch
- File path assumptions that only work locally

Check `.env`:

```bash
cat .env
```

Do not paste secrets into public chats or issues.

For Node.js apps, ensure the server listens on:

```text
0.0.0.0
```

Not only:

```text
localhost
```

---

## 7. Problem: Container Keeps Restarting

Check status:

```bash
docker ps -a
```

Look for:

```text
Restarting
Exited
```

Check logs:

```bash
docker logs app --tail=200
```

Inspect container:

```bash
docker inspect app
```

Common causes:

- Missing environment variable
- Bad command
- App exits immediately
- Port conflict
- Database unavailable
- Permission error

Temporarily start with logs visible:

```bash
docker compose up app
```

This usually reveals the real error.

---

## 8. Problem: Grafana Login Does Not Work

Check `.env`:

```bash
grep GRAFANA .env
```

If you changed the admin password after first startup, environment variables may not update the existing Grafana database.

Reset Grafana admin password:

```bash
docker compose exec grafana grafana cli admin reset-admin-password 'new-secure-password'
```

Then log in again.

---

## 9. Problem: Prometheus Datasource Not Working

Check Prometheus container:

```bash
docker ps | grep prometheus
```

Check logs:

```bash
docker compose logs prometheus
```

Check config:

```bash
cat prometheus/prometheus.yml
```

From Grafana, datasource URL should be:

```text
http://prometheus:9090
```

Not:

```text
localhost:9090
```

Inside Docker Compose, services talk to each other using service names.

---

## 10. Problem: Node Exporter Metrics Missing

Check node-exporter:

```bash
docker ps | grep node-exporter
```

Check Prometheus targets from Grafana using PromQL:

```promql
up
```

Expected:

```text
node-exporter = 1
prometheus = 1
```

If node-exporter is down:

```bash
docker compose logs node-exporter
```

Make sure the compose file includes:

```yaml
pid: host
volumes:
  - "/:/host:ro,rslave"
```

---

## 11. Problem: Loki Logs Missing in Grafana

Check Loki:

```bash
docker ps | grep loki
```

Check Promtail:

```bash
docker ps | grep promtail
```

Check logs:

```bash
docker compose logs loki

docker compose logs promtail
```

In Grafana Explore, use:

```logql
{container=~".*"}
```

If no logs appear:

- Check Promtail can access Docker socket
- Check `/var/lib/docker/containers` is mounted
- Check Loki URL inside Promtail config is `http://loki:3100/loki/api/v1/push`

---

## 12. Problem: Server Runs Out of Memory

Check memory:

```bash
free -h
```

Check running containers:

```bash
docker stats
```

Common fixes:

- Add swap
- Reduce Prometheus retention
- Reduce Loki retention
- Remove unused containers/images
- Avoid running heavy databases on 1 GB RAM
- Avoid running app build process on tiny VPS

Add swap:

```bash
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

Reduce Prometheus retention in compose:

```yaml
--storage.tsdb.retention.time=3d
--storage.tsdb.retention.size=512MB
```

Reduce Loki retention:

```yaml
retention_period: 72h
```

Restart:

```bash
docker compose up -d
```

---

## 13. Problem: Disk Is Full

Check disk:

```bash
df -h
```

Find large directories:

```bash
sudo du -h /var/lib/docker --max-depth=1 | sort -h
sudo du -h /opt/axelyn-app --max-depth=2 | sort -h
```

Clean unused Docker data:

```bash
docker system df
docker image prune -a
```

Be careful with volumes:

```bash
docker volume ls
```

Do not delete volumes unless you understand what data they contain.

Check logs:

```bash
sudo journalctl --disk-usage
```

Clean old system logs:

```bash
sudo journalctl --vacuum-time=7d
```

---

## 14. Problem: Docker Compose Changes Do Not Apply

After editing `docker-compose.yml`, run:

```bash
docker compose config
```

This validates the file.

Then apply:

```bash
docker compose up -d
```

If image build changed:

```bash
docker compose up -d --build
```

If environment variables changed, recreate containers:

```bash
docker compose up -d --force-recreate
```

---

## 15. Problem: App Does Not Restart After Reboot

Check restart policy:

```bash
docker inspect app | grep -i restart -A 5
```

The compose service should include:

```yaml
restart: unless-stopped
```

Check Docker service:

```bash
sudo systemctl status docker
```

Enable Docker on boot:

```bash
sudo systemctl enable docker
```

Test reboot:

```bash
sudo reboot
```

Reconnect and check:

```bash
docker ps
```

---

## 16. Problem: Cannot Pull Docker Images

Symptoms:

- `docker compose pull` fails
- DNS resolution error
- TLS timeout
- Rate limit

Check internet from server:

```bash
curl -I https://registry-1.docker.io
```

Check DNS:

```bash
cat /etc/resolv.conf
```

Try restart Docker:

```bash
sudo systemctl restart docker
```

If Docker Hub rate limit is the problem, wait or authenticate:

```bash
docker login
```

---

## 17. Problem: Database Connection Fails

Common causes:

- Wrong host
- Wrong port
- Wrong password
- Database not reachable from app container
- SSL requirement mismatch
- Database only allows local connections

If the database is another Compose service, use the service name:

```text
postgres:5432
```

Not:

```text
localhost:5432
```

Inside a container, `localhost` means the container itself, not the VPS.

Test from app container:

```bash
docker compose exec app sh
```

Then try connecting using your app's database client/tool.

---

## 18. Problem: Local VM Testing Does Not Match Real VPS

Local testing can differ because:

- Local DNS is fake
- HTTPS may use internal certificates
- Ports may be forwarded differently
- VM networking may block inbound traffic
- Public Let's Encrypt cannot validate private IPs

For local testing:

- Use HTTP first
- Use hosts file entries
- Use Caddy `tls internal` only if you understand local CA trust
- Save real HTTPS testing for a public domain and VPS

---

## 19. Emergency Recovery Checklist

When everything is broken:

```bash
cd /opt/axelyn-app
```

Check resources:

```bash
free -h
df -h
```

Check containers:

```bash
docker ps -a
```

Check full logs:

```bash
docker compose logs --tail=300
```

Restart stack:

```bash
docker compose restart
```

If that fails:

```bash
docker compose down
docker compose up -d
```

If disk is full, clean carefully:

```bash
docker system df
docker image prune -a
sudo journalctl --vacuum-time=7d
```

If app is the problem, temporarily serve a maintenance page through Caddy or rollback to the previous app image.

---

## 20. When to Ask for Help

Ask for help when:

- Production is down and logs are unclear
- You are unsure whether deleting data is safe
- Database backup/restore is involved
- Security keys or secrets may be exposed
- You are changing DNS, SSL, or firewall under pressure
- You do not have a rollback plan

A small production issue can become a major incident if you guess.

---

## Need Help?

Axelyn helps AI-built apps and small SaaS products go from local/demo to production-ready.

If your app works locally but breaks in production, Axelyn can help with:

- Deployment debugging
- VPS setup
- Docker Compose
- Caddy reverse proxy
- SSL
- Logs
- Monitoring
- Backups
- Production readiness checks
