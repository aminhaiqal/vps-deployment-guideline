# Production Checklist: Before You Put Users on Your VPS App

> Your app working locally is not the same as being production-ready.

Use this checklist before launching an app on a VPS, especially if the app was built quickly with AI tools, templates, or fast iteration.

This checklist is intentionally practical. It is not about looking sophisticated. It is about avoiding painful production mistakes.

---

## 0. Launch Readiness Score

Use this quick scoring system:

```text
0-10 checked: Not ready
11-25 checked: Prototype online, not production-ready
26-40 checked: Reasonable small production baseline
41+ checked: Strong baseline for early users
```

Do not launch to real users if you cannot recover from failure.

---

## 1. Ownership

- [ ] Someone owns the server
- [ ] Someone owns DNS access
- [ ] Someone owns deployment access
- [ ] Someone owns database access
- [ ] Someone knows how to restart the app
- [ ] Someone knows how to read logs
- [ ] Someone knows how to restore from backup

If nobody owns production, production owns you.

---

## 2. Server Baseline

- [ ] Server runs Ubuntu LTS or another stable server OS
- [ ] System packages are updated
- [ ] Non-root deploy user exists
- [ ] Root SSH login is disabled
- [ ] Password SSH login is disabled
- [ ] SSH key login works
- [ ] Firewall is enabled
- [ ] Only required ports are open
- [ ] Automatic security updates are considered or enabled
- [ ] Swap is configured for low-memory VPS

Recommended public ports:

```text
22/tcp   SSH
80/tcp   HTTP
443/tcp  HTTPS
```

Avoid exposing internal service ports publicly.

---

## 3. DNS and Domain

- [ ] Domain points to the correct server IP
- [ ] Root domain has correct A record
- [ ] App subdomain has correct A/CNAME record
- [ ] Grafana/admin subdomain is intentional
- [ ] No stale DNS records point to old infrastructure
- [ ] DNS provider access is secured
- [ ] DNS changes are documented

Common records:

```text
A     example.com           YOUR_SERVER_IP
A     app.example.com       YOUR_SERVER_IP
A     grafana.example.com   YOUR_SERVER_IP
```

---

## 4. HTTPS and Reverse Proxy

- [ ] HTTPS works
- [ ] HTTP redirects to HTTPS where appropriate
- [ ] SSL certificates renew automatically
- [ ] Reverse proxy is configured clearly
- [ ] App is not directly exposed on random public ports
- [ ] Admin dashboards are protected
- [ ] Compression is enabled if useful
- [ ] Large upload limits are configured if needed

Recommended reverse proxy:

```text
Caddy
```

Reason:

```text
Open source, simple config, automatic HTTPS, low operational burden.
```

---

## 5. Docker and Runtime

- [ ] App runs in Docker or another reproducible runtime
- [ ] Docker Compose file is committed or backed up
- [ ] Containers use restart policies
- [ ] App container has clear environment variables
- [ ] App exposes only required internal ports
- [ ] Logs are not allowed to grow forever
- [ ] Old images can be cleaned safely
- [ ] Container names are understandable

Recommended restart policy:

```yaml
restart: unless-stopped
```

Recommended Docker log limits:

```yaml
logging:
  driver: json-file
  options:
    max-size: "10m"
    max-file: "3"
```

---

## 6. Environment Variables and Secrets

- [ ] `.env` file exists only on the server or secure secret store
- [ ] `.env` is not committed to Git
- [ ] API keys are not hardcoded
- [ ] Database passwords are not hardcoded
- [ ] JWT/session secrets are strong
- [ ] Production and development secrets are different
- [ ] Old keys are rotated if exposed
- [ ] Only necessary people have access to secrets

Search your repo before launch:

```bash
grep -R "sk-" .
grep -R "password" .
grep -R "SECRET" .
```

Do not paste real secrets into AI tools, public issues, Discord, or screenshots.

---

## 7. Application Health

- [ ] App starts successfully after fresh deploy
- [ ] App survives container restart
- [ ] App survives server reboot
- [ ] App binds to `0.0.0.0`, not only `localhost`
- [ ] App has a health endpoint if possible
- [ ] Critical pages/routes load correctly
- [ ] Login/auth flow works in production
- [ ] File uploads work if used
- [ ] Background jobs work if used
- [ ] Scheduled tasks work if used

Test restart:

```bash
docker compose restart app
```

Test reboot:

```bash
sudo reboot
```

---

## 8. Database

- [ ] Database location is known
- [ ] Database credentials are secured
- [ ] Database is not publicly exposed unless required
- [ ] Production database is separate from development
- [ ] Migrations are documented
- [ ] Backup process exists
- [ ] Restore process has been tested
- [ ] Database disk usage is monitored
- [ ] Connection string uses correct production host

The most important database question:

```text
Can you restore the app if the database disappears today?
```

If the answer is no, the app is not production-ready.

---

## 9. Backups

- [ ] App configuration is backed up
- [ ] Database is backed up
- [ ] Uploaded files/object storage are backed up
- [ ] Backup schedule exists
- [ ] Backup retention is defined
- [ ] Backups are stored away from the app server if possible
- [ ] Restore procedure is documented
- [ ] Restore has been tested at least once

Backup without restore testing is just hope.

Minimum backup policy:

```text
Daily backup
7-14 days retention
Off-server copy for important data
Quarterly restore test
```

For early MVPs, even a simple documented restore test is better than nothing.

---

## 10. Monitoring

- [ ] Server CPU is monitored
- [ ] Server memory is monitored
- [ ] Disk usage is monitored
- [ ] App container status is monitored
- [ ] Uptime is monitored
- [ ] Prometheus is collecting metrics
- [ ] Grafana can display dashboards
- [ ] You know where to look when the app is slow

Minimum monitoring stack:

```text
Prometheus
Grafana
Node Exporter
```

Key things to watch:

```text
CPU usage
Memory available
Disk free space
Container restarts
HTTP availability
```

---

## 11. Logging

- [ ] App logs are accessible
- [ ] Reverse proxy logs are accessible
- [ ] Logs are collected into Loki or another log system
- [ ] Logs have retention limits
- [ ] Logs do not leak secrets
- [ ] You can filter logs by container/service
- [ ] You can inspect errors after a user reports a bug

Minimum logging stack:

```text
Docker logs
Promtail
Loki
Grafana Explore
```

Useful command:

```bash
docker compose logs -f app
```

Useful Loki query:

```logql
{container=~".*app.*"}
```

---

## 12. Alerts

- [ ] Someone gets notified if the app is down
- [ ] Someone gets notified if disk is almost full
- [ ] Someone gets notified if memory is dangerously low
- [ ] Someone gets notified if backups fail
- [ ] Alert destination is tested

Simple early alerting is enough.

Start with:

```text
Uptime alert
Disk usage alert
Backup failure alert
```

Do not overbuild alerts before you have users.

---

## 13. Security Basics

- [ ] SSH keys only
- [ ] Root login disabled
- [ ] Firewall enabled
- [ ] HTTPS enabled
- [ ] Secrets protected
- [ ] Admin dashboard protected
- [ ] Grafana password changed
- [ ] No public database port unless required
- [ ] No public Prometheus/Loki ports
- [ ] Dependencies are updated before launch
- [ ] Sensitive routes require authentication
- [ ] Rate limiting is considered for public APIs

Never expose these publicly without strong access control:

```text
Prometheus
Loki
Databases
Redis
Docker socket
Admin panels
Internal APIs
```

---

## 14. Deployment Process

- [ ] Deployment command is documented
- [ ] Build process is reproducible
- [ ] Rollback process is documented
- [ ] Environment variables are documented
- [ ] App can be redeployed by someone else
- [ ] Deployment does not require random manual steps
- [ ] Failed deploy does not destroy working production

Minimum deployment command:

```bash
docker compose up -d --build
```

Minimum rollback strategy:

```text
Know the previous working commit/image.
Know how to redeploy it.
Know how to restore the previous database if migrations are involved.
```

---

## 15. Performance and Capacity

- [ ] App response time is acceptable
- [ ] VPS has enough RAM for app + monitoring
- [ ] Disk has enough free space
- [ ] Logs have retention limits
- [ ] Heavy background jobs do not block web requests
- [ ] Database queries are not obviously slow
- [ ] File uploads have size limits
- [ ] API endpoints have reasonable timeouts

For low-memory VPS setups:

- Keep retention short
- Avoid too many containers
- Avoid heavy databases unless needed
- Use swap
- Watch memory after deploys

---

## 16. Recovery Plan

- [ ] You know how to restart the app
- [ ] You know how to restart the whole stack
- [ ] You know how to reboot the server
- [ ] You know how to restore config backup
- [ ] You know how to restore database backup
- [ ] You know how to check logs after failure
- [ ] You know how to contact VPS provider support

Emergency commands:

```bash
cd /opt/axelyn-app
docker ps -a
docker compose logs --tail=200
docker compose restart
free -h
df -h
```

---

## 17. Documentation

- [ ] Server IP is documented securely
- [ ] Domain records are documented
- [ ] Deployment steps are documented
- [ ] Backup steps are documented
- [ ] Restore steps are documented
- [ ] Environment variable names are documented
- [ ] Common troubleshooting steps are documented
- [ ] Access ownership is documented

Documentation does not need to be fancy. It needs to exist before panic happens.

---

## 18. Final Pre-Launch Test

Run these before announcing the app:

- [ ] Open app in browser
- [ ] Test HTTPS
- [ ] Test login
- [ ] Test critical user flow
- [ ] Test database write
- [ ] Test file upload if used
- [ ] Restart app container
- [ ] Reboot server
- [ ] Confirm app comes back
- [ ] Confirm logs appear
- [ ] Confirm metrics appear
- [ ] Run backup
- [ ] Confirm backup file exists

Useful commands:

```bash
docker compose restart app
sudo reboot
docker ps
docker compose logs --tail=100 app
./backup.sh
```

---

## 19. Red Flags: Do Not Launch Yet

Do not launch to real users if:

- [ ] You do not have database backups
- [ ] You cannot restore from backup
- [ ] You do not know where logs are
- [ ] You do not know how to restart the app
- [ ] Your `.env` file is in Git
- [ ] Your database is publicly exposed by accident
- [ ] Grafana/Prometheus/Loki is publicly exposed without protection
- [ ] Your app only works when you manually run a command in SSH
- [ ] A reboot breaks everything

These are not small details. These are production risks.

---

## 20. Good Enough for Early Production

For an early MVP, you do not need perfect infrastructure.

You need:

- App can deploy reliably
- HTTPS works
- Secrets are protected
- Logs are visible
- Metrics are visible
- Backups exist
- Restore is tested
- Server survives reboot
- Someone knows what to do when it breaks

That is the real baseline.

---

## Need a Second Opinion?

Axelyn helps AI-built apps and small SaaS products become production-ready.

If you built the app but do not want to fight servers, Docker, SSL, monitoring, logs, backups, and deployment issues, Axelyn handles the production part.

You build the product. Axelyn makes it run properly.
