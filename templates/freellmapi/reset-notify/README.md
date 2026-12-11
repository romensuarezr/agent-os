# FreeLLMAPI reset-code → Brevo email bridge

FreeLLMAPI has no mailer. Its `POST /api/auth/forgot-password` endpoint mints a
one-time reset code and prints it in the container logs; the dashboard's "Send
code" button simply triggers that. This bridge watches the logs and emails the
code through the Brevo SMTP relay, so the flow feels like a normal web app
without patching the upstream image.

## Components

| File | Destination on the FreeLLMAPI host |
|---|---|
| `notify.py` | `/opt/freellmapi-reset-notify/notify.py` |
| `freellmapi-reset-notify.service` | `/etc/systemd/system/freellmapi-reset-notify.service` |
| `brevo.env.example` | `/etc/freellmapi-reset-notify/brevo.env` (root, mode 600) |

State (last processed log timestamp and already-emailed codes) lives in
`/var/lib/freellmapi-reset-notify/`.

## Deploy

```bash
sudo install -D -m 755 notify.py /opt/freellmapi-reset-notify/notify.py
sudo install -D -m 644 freellmapi-reset-notify.service /etc/systemd/system/freellmapi-reset-notify.service
sudo install -D -m 600 -o root -g root brevo.env /etc/freellmapi-reset-notify/brevo.env
sudo systemctl daemon-reload
sudo systemctl enable --now freellmapi-reset-notify
```

## Verify

```bash
systemctl status freellmapi-reset-notify --no-pager
journalctl -u freellmapi-reset-notify -n 20 --no-pager
curl -s -X POST http://127.0.0.1:3001/api/auth/forgot-password \
  -H 'Content-Type: application/json' -d '{}'
# within a few seconds journalctl should log "reset code emailed to ..."
```

The email goes only to `MAIL_TO` (the FreeLLMAPI account owner). Codes expire
after 15 minutes and only the latest one is valid; requesting a new code
invalidates the previous one.

## Security notes

- The bridge runs as root because it reads `docker logs` through the Docker
  socket (root-equivalent). It only reads logs and sends SMTP.
- Secrets are injected via `EnvironmentFile`; the file must stay root-owned and
  mode 600. Source of truth: Infisical.
- The code is never written to the journal; only delivery outcomes are logged.
- If the upstream image changes its log format, update `CODE_PATTERN` and pin
  the image tag to avoid silent breakage after an unattended update.
