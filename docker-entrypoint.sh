#!/usr/bin/env bash
set -euo pipefail

# Build the mandatory credentials file from env, mode 600
CREDS=/config/creds
: "${WP_USER:?set WP_USER}"
: "${WP_PASS:?set WP_PASS}"
printf '%s:%s\n' "$WP_USER" "$WP_PASS" > "$CREDS"
chmod 600 "$CREDS"
export WATCHPOST_CREDS="$CREDS"

# Seed the board on first run only (keeps your volume data afterwards)
if [ ! -f /app/data/board.json ]; then
  python3 tools/demo_data.py || true
  python3 board.py || true
fi

# App stays on loopback as the author intended
python3 server.py --port 8470 &
APP_PID=$!

# Wait until it's actually listening, then bridge to 0.0.0.0:8080
for i in $(seq 1 30); do
  if socat -u OPEN:/dev/null TCP:127.0.0.1:8470 2>/dev/null; then break; fi
  sleep 0.5
done
socat TCP-LISTEN:8080,fork,reuseaddr TCP:127.0.0.1:8470 &
SOCAT_PID=$!

wait -n "$APP_PID" "$SOCAT_PID"
