# Compose stack updater

Safe recurring updates for Docker Compose stacks running with mutable tags
(`:latest`). Unlike Watchtower, it backs up persistent data first, checks
health after recreating, and rolls back both the image and the volume when the
new version is not healthy.

## Flow per stack

1. `flock` prevents overlapping runs.
2. `docker compose pull` and image-ID comparison. If the digest did not change,
   nothing is recreated.
3. Timestamped backup of the compose directory and every named volume.
4. Recreate the service with `docker compose up -d --force-recreate`.
5. Health check: container running + Docker health status + HTTP endpoint,
   with a per-stack timeout.
6. On failure: capture logs, stop the service, restore volume backups, retag the
   previous image, recreate it and re-run the health check.
7. Failure notifications are emailed through the configured SMTP relay
   (`NOTIFY_ENV_FILE`), reusing the Brevo credentials of the fleet.

Backups live in `/var/backups/agent-os-updates/<stack>/<timestamp>/` and the
last 5 are retained. State and history live in
`/var/lib/agent-os-compose-update/`.

## Configuration

`/etc/agent-os/compose-update.conf`, one line per stack:

```
stack|compose_dir|compose_file|service|container|image_ref|health_url|timeout_seconds
```

See `compose-update.conf.example`. The Tailscale bind IP belongs in the health
URL because the containers are not published on `127.0.0.1`.

## Deploy

```bash
sudo install -D -m 755 update-compose-stack.sh /opt/agent-os-compose-update/update-compose-stack.sh
sudo install -D -m 600 compose-update.conf.example /etc/agent-os/compose-update.conf
sudo install -D -m 644 agent-os-compose-update.service /etc/systemd/system/agent-os-compose-update.service
sudo install -D -m 644 agent-os-compose-update.timer /etc/systemd/system/agent-os-compose-update.timer
sudo systemctl daemon-reload
sudo systemctl enable --now agent-os-compose-update.timer
```

Manual run and verification:

```bash
sudo systemctl start agent-os-compose-update.service
journalctl -u agent-os-compose-update.service -n 100 --no-pager
systemctl list-timers agent-os-compose-update.timer
```

## Notes

- The timer runs Sundays at 04:30 UTC with a randomized delay of up to 10
  minutes and catches up after downtime (`Persistent=true`).
- Rolling back a database migration is only safe because the volume backup is
  restored before starting the old image.
- Old images are not pruned automatically. After a few successful updates, run
  `docker image prune` manually or add a retention policy.
- If an upstream image changes a service's log format or API paths, update the
  health URL / integrations that depend on it (for example, the FreeLLMAPI
  reset-code watcher).
