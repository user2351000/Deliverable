#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: start-desktop-tunnel.sh <desktop-service-url>" >&2
  exit 2
fi

CLOUDFLARED="$RUNNER_TEMP/cloudflared"
STOP_DIR="$(mktemp -d "$RUNNER_TEMP/desktop-stop.XXXXXX")"
STOP_TOKEN="$(openssl rand -hex 32)"
STOP_TUNNEL_PID=""
DESKTOP_TUNNEL_PID=""
PHP_PID=""
TUNNEL_PID=""
TUNNEL_URL=""
MAX_RUNTIME_SECONDS=$((5 * 60 * 60 + 50 * 60))

if [[ ! "${DESKTOP_STARTED_AT:-}" =~ ^[0-9]+$ ]]; then
  echo "DESKTOP_STARTED_AT must be a Unix timestamp" >&2
  exit 1
fi

mkdir "$STOP_DIR/www"
printf '%s\n' "$STOP_TOKEN" > "$STOP_DIR/token"
chmod 600 "$STOP_DIR/token"

cleanup() {
  local pid
  for pid in "$DESKTOP_TUNNEL_PID" "$STOP_TUNNEL_PID" "$PHP_PID"; do
    if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
      kill "$pid" 2>/dev/null || echo "Could not stop process $pid during cleanup" >&2
    fi
    if [[ -n "$pid" ]]; then
      wait "$pid" 2>/dev/null || true
    fi
  done
  rm -f "$STOP_DIR/stop-request" "$STOP_DIR/token"
  rmdir "$STOP_DIR/www" "$STOP_DIR"
}
trap cleanup EXIT

launch_tunnel() {
  local name="$1"
  local target="$2"
  local log_file="$RUNNER_TEMP/${name}-tunnel.log"
  local attempt
  local index
  local pid
  local url

  for attempt in 1 2 3 4; do
    : > "$log_file"
    "$CLOUDFLARED" tunnel --url "$target" --no-autoupdate > "$log_file" 2>&1 &
    pid=$!

    for ((index = 0; index < 30; index++)); do
      url="$(grep -oE 'https://[a-zA-Z0-9-]+\.trycloudflare\.com' "$log_file" | head -n 1 || true)"
      if [[ -n "$url" ]]; then
        TUNNEL_PID="$pid"
        TUNNEL_URL="$url"
        return 0
      fi

      if ! kill -0 "$pid" 2>/dev/null; then
        break
      fi
      sleep 2
    done

    if kill -0 "$pid" 2>/dev/null; then
      kill "$pid"
    fi
    wait "$pid" 2>/dev/null || true
    echo "Cloudflare tunnel retry ${attempt}/4 ($name)"
    cat "$log_file"
    if [[ "$attempt" -lt 4 ]]; then
      sleep $((attempt * 15))
    fi
  done

  echo "Could not create the $name Cloudflare tunnel" >&2
  return 1
}

STOP_TOKEN_FILE="$STOP_DIR/token" STOP_REQUEST_FILE="$STOP_DIR/stop-request" \
  php -S 127.0.0.1:8080 -t "$STOP_DIR/www" "$GITHUB_WORKSPACE/.github/scripts/stop-desktop.php" \
  > "$RUNNER_TEMP/desktop-stop-server.log" 2>&1 &
PHP_PID=$!

curl --fail --silent --show-error --retry 30 --retry-delay 1 --retry-connrefused \
  http://127.0.0.1:8080/health >/dev/null

if ! launch_tunnel stop http://127.0.0.1:8080; then
  cat "$RUNNER_TEMP/stop-tunnel.log"
  exit 1
fi
STOP_TUNNEL_PID="$TUNNEL_PID"
STOP_TUNNEL_URL="$TUNNEL_URL"
echo "停止URL: $STOP_TUNNEL_URL/stop/$STOP_TOKEN"

if ! launch_tunnel desktop "$1"; then
  cat "$RUNNER_TEMP/desktop-tunnel.log"
  exit 1
fi
DESKTOP_TUNNEL_PID="$TUNNEL_PID"
echo "デスクトップURL: $TUNNEL_URL"

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    printf '## Desktop session\n\n'
    printf -- '- Desktop: [Open desktop](%s)\n' "$TUNNEL_URL"
    printf -- '- Stop: [Stop gracefully](%s/stop/%s)\n' "$STOP_TUNNEL_URL" "$STOP_TOKEN"
    printf -- '- Automatically stops after 5 hours 50 minutes.\n'
  } >> "$GITHUB_STEP_SUMMARY"
fi

while true; do
  if [[ -f "$STOP_DIR/stop-request" ]]; then
    echo "停止リクエストを受信しました"
    break
  fi

  elapsed=$(( $(date +%s) - DESKTOP_STARTED_AT ))
  if (( elapsed >= MAX_RUNTIME_SECONDS )); then
    echo "5時間50分が経過したため、セッションを正常終了します"
    break
  fi

  if ! kill -0 "$DESKTOP_TUNNEL_PID" 2>/dev/null; then
    echo "Desktop Cloudflare tunnel exited unexpectedly" >&2
    exit 1
  fi
  if ! kill -0 "$STOP_TUNNEL_PID" 2>/dev/null; then
    echo "Stop Cloudflare tunnel exited unexpectedly" >&2
    exit 1
  fi
  sleep 5
done

for pid in "$DESKTOP_TUNNEL_PID" "$STOP_TUNNEL_PID"; do
  if kill -0 "$pid" 2>/dev/null; then
    kill "$pid"
  fi
  wait "$pid" 2>/dev/null || true
done
DESKTOP_TUNNEL_PID=""
STOP_TUNNEL_PID=""
