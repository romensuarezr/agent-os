#!/usr/bin/env python3
"""FreeLLMAPI reset-code → Brevo email bridge.

FreeLLMAPI (ghcr.io/tashfeenahmed/freellmapi) has no mailer: when the dashboard
asks for a password reset it only prints a one-time code to the container logs.
This bridge watches those logs and emails the code through the Brevo SMTP relay,
so the "Send code" button behaves like a normal web app without patching the
upstream image.

Deployed as `freellmapi-reset-notify.service` on the FreeLLMAPI host.
Configuration comes from an EnvironmentFile (see brevo.env.example).
"""

from __future__ import annotations

import json
import os
import re
import smtplib
import ssl
import subprocess
import sys
import time
from email.message import EmailMessage
from pathlib import Path

STATE_DIR = Path(os.environ.get("STATE_DIR", "/var/lib/freellmapi-reset-notify"))
SEEN_FILE = STATE_DIR / "seen-codes.json"
LAST_TS_FILE = STATE_DIR / "last-timestamp"
CONTAINER_FILTER = os.environ.get("CONTAINER_FILTER", "name=freellmapi")
CODE_PATTERN = re.compile(r"Password-reset code:\s*([A-Z0-9]{6,})")
MAX_SEEN = 80
LOOKBACK_SECONDS = 120
SEND_ATTEMPTS = 3
RECONNECT_DELAY = 3


def log(message: str) -> None:
    print(f"[reset-notify] {message}", flush=True)


def load_json(path: Path, default):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return default


def save_json(path: Path, data) -> None:
    tmp = path.with_suffix(path.suffix + ".tmp")
    tmp.write_text(json.dumps(data), encoding="utf-8")
    os.chmod(tmp, 0o600)
    tmp.replace(path)


def send_email(code: str) -> None:
    host = os.environ["BREVO_SMTP_HOST"]
    port = int(os.environ.get("BREVO_SMTP_PORT", "587"))
    user = os.environ["BREVO_SMTP_USER"]
    password = os.environ["BREVO_SMTP_KEY"]
    from_email = os.environ.get("MAIL_FROM", "seguridad@romensuarez.com")
    from_name = os.environ.get("MAIL_FROM_NAME", "Romén Suárez")
    to_email = os.environ["MAIL_TO"]

    text = f"""Hola,

Tu código de recuperación de FreeLLMAPI es:

    {code}

Caduca en 15 minutos y solo puede usarse una vez.
Si no lo has solicitado tú, ignora este correo.

— Agent OS
"""
    html = f"""\
<!doctype html>
<html lang="es">
  <body style="margin:0;padding:24px;background:#f8fafc;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;color:#1e293b;">
    <div style="max-width:520px;margin:0 auto;background:#ffffff;border:1px solid #e2e8f0;border-radius:12px;padding:32px;">
      <p style="margin:0 0 8px;font-size:13px;letter-spacing:.08em;text-transform:uppercase;color:#64748b;font-weight:600;">FreeLLMAPI</p>
      <h1 style="margin:0 0 16px;font-size:22px;color:#0d2635;">Código de recuperación de contraseña</h1>
      <p style="margin:0 0 20px;font-size:15px;line-height:1.6;color:#475569;">Introduce este código en la pantalla de restablecimiento. Caduca en <strong>15 minutos</strong> y solo puede usarse una vez.</p>
      <div style="margin:24px 0;padding:18px;background:#f1f5f9;border-radius:10px;text-align:center;">
        <span style="font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;font-size:30px;font-weight:700;letter-spacing:.18em;color:#0d2635;">{code}</span>
      </div>
      <p style="margin:0;font-size:13px;line-height:1.6;color:#94a3b8;">Si no has solicitado el cambio, ignora este correo: el código caducará solo.</p>
    </div>
  </body>
</html>
"""
    message = EmailMessage()
    message["From"] = f"{from_name} <{from_email}>"
    message["To"] = to_email
    message["Subject"] = "FreeLLMAPI — Código de recuperación de contraseña"
    message.set_content(text)
    message.add_alternative(html, subtype="html")

    context = ssl.create_default_context()
    with smtplib.SMTP(host, port, timeout=20) as smtp:
        smtp.ehlo()
        smtp.starttls(context=context)
        smtp.ehlo()
        smtp.login(user, password)
        smtp.send_message(message)


def find_container() -> str | None:
    try:
        output = subprocess.check_output(
            ["docker", "ps", "-q", "--filter", CONTAINER_FILTER],
            text=True,
            stderr=subprocess.DEVNULL,
        ).strip()
        return output.splitlines()[0] if output else None
    except Exception as exc:
        log(f"docker ps failed: {exc}")
        return None


def initial_since() -> str:
    try:
        timestamp = LAST_TS_FILE.read_text(encoding="utf-8").strip()
        if timestamp:
            return timestamp
    except Exception:
        pass
    return str(int(time.time()) - LOOKBACK_SECONDS)


def split_timestamp(line: str) -> tuple[str | None, str]:
    # `docker logs --timestamps` prefixes each line with RFC3339Nano + space.
    match = re.match(r"^(\d{4}-\d{2}-\d{2}T\S+Z)\s(.*)$", line)
    if match:
        return match.group(1), match.group(2)
    return None, line


def handle_code(code: str, seen: list[str]) -> None:
    if code in seen:
        return

    delivered = False
    for attempt in range(1, SEND_ATTEMPTS + 1):
        try:
            send_email(code)
            delivered = True
            log(f"reset code emailed to {os.environ.get('MAIL_TO', 'configured recipient')}")
            break
        except Exception as exc:
            log(f"email attempt {attempt}/{SEND_ATTEMPTS} failed: {exc}")
            if attempt < SEND_ATTEMPTS:
                time.sleep(5)

    if not delivered:
        log("could not deliver this code by email; it remains available in the container logs")

    seen.append(code)
    del seen[:-MAX_SEEN]
    save_json(SEEN_FILE, seen)


def follow() -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    seen = load_json(SEEN_FILE, [])
    since = initial_since()
    log(f"watching '{CONTAINER_FILTER}' logs since {since}")

    while True:
        container_id = find_container()
        if not container_id:
            log("FreeLLMAPI container not found; retrying in 10s")
            time.sleep(10)
            continue

        command = [
            "docker", "logs", "--follow", "--timestamps", "--since", since, container_id,
        ]
        try:
            process = subprocess.Popen(
                command,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                bufsize=1,
            )
        except Exception as exc:
            log(f"cannot start docker logs: {exc}")
            time.sleep(10)
            continue

        last_timestamp = since
        try:
            assert process.stdout is not None
            for raw_line in process.stdout:
                timestamp, message = split_timestamp(raw_line.rstrip("\n"))
                if timestamp and timestamp > last_timestamp:
                    last_timestamp = timestamp
                match = CODE_PATTERN.search(message)
                if match:
                    handle_code(match.group(1), seen)
        finally:
            process.terminate()
            try:
                process.wait(timeout=5)
            except Exception:
                process.kill()

        if last_timestamp != since:
            LAST_TS_FILE.write_text(last_timestamp, encoding="utf-8")
            os.chmod(LAST_TS_FILE, 0o600)
            since = last_timestamp
        time.sleep(RECONNECT_DELAY)


if __name__ == "__main__":
    try:
        follow()
    except KeyboardInterrupt:
        sys.exit(0)
