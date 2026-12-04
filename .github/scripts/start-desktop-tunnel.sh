#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: start-desktop-tunnel.sh <desktop-service-url>" >&2
  exit 2
fi

CLOUDFLARED="$RUNNER_TEMP/cloudflared"
STOP_DIR="$(mktemp -d "$RUNNER_TEMP/desktop-session.XXXXXX")"
STOP_TOKEN="$(openssl rand -hex 32)"
STOP_REQUEST_FILE="$STOP_DIR/stop-request"
DESKTOP_TUNNEL_PID=""
PROXY_PID=""
TUNNEL_PID=""
TUNNEL_URL=""
MAX_RUNTIME_SECONDS=$((5 * 60 * 60 + 50 * 60))

if [[ ! "${DESKTOP_STARTED_AT:-}" =~ ^[0-9]+$ ]]; then
  echo "DESKTOP_STARTED_AT must be a Unix timestamp" >&2
  exit 1
fi

cleanup() {
  local pid
  for pid in "$DESKTOP_TUNNEL_PID" "$PROXY_PID"; do
    if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
      kill "$pid" 2>/dev/null || echo "Could not stop process $pid during cleanup" >&2
    fi
    if [[ -n "$pid" ]]; then
      wait "$pid" 2>/dev/null || true
    fi
  done
  rm -f "$STOP_REQUEST_FILE"
  rmdir "$STOP_DIR"
}
trap cleanup EXIT

launch_tunnel() {
  local target="$1"
  local log_file="$RUNNER_TEMP/cloudflared.log"
  local attempt
  local index
  local pid
  local url
  local last_line
  local current_line
  local retry_delay

  for attempt in 1 2 3 4 5; do
    echo "Starting Cloudflare Quick Tunnel (attempt ${attempt}/5)"
    : > "$log_file"
    "$CLOUDFLARED" tunnel --url "$target" --no-autoupdate > "$log_file" 2>&1 &
    pid=$!
    last_line=0

    for ((index = 0; index < 30; index++)); do
      current_line=$(wc -l < "$log_file")
      if (( current_line > last_line )); then
        sed -n "$((last_line + 1)),${current_line}p" "$log_file"
        last_line="$current_line"
      fi

      url="$(grep -oE 'https://[a-zA-Z0-9-]+\.trycloudflare\.com' "$log_file" | head -n 1 || true)"
      if [[ -n "$url" ]]; then
        TUNNEL_PID="$pid"
        TUNNEL_URL="$url"
        return 0
      fi

      if grep -Eqi 'quick tunnel provisioning failed|tunnelstore request failed' "$log_file"; then
        echo "Cloudflare rejected Quick Tunnel provisioning; retrying with backoff"
        break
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
    if [[ "$attempt" -lt 5 ]]; then
      retry_delay=$((30 * 2 ** (attempt - 1)))
      echo "Retrying Quick Tunnel in ${retry_delay}s"
      sleep "$retry_delay"
    fi
  done

  echo "Could not create the Cloudflare Quick Tunnel after 5 attempts." >&2
  echo "If this continues, Cloudflare is rate-limiting account-less Quick Tunnels (HTTP 429)." >&2
  return 1
}

STOP_TOKEN="$STOP_TOKEN" STOP_REQUEST_FILE="$STOP_REQUEST_FILE" \
  node "$GITHUB_WORKSPACE/.github/scripts/desktop-proxy.js" \
  > "$RUNNER_TEMP/desktop-proxy.log" 2>&1 &
PROXY_PID=$!

curl --fail --silent --show-error --retry 30 --retry-delay 1 --retry-connrefused \
  http://127.0.0.1:8080/health >/dev/null

if ! launch_tunnel http://127.0.0.1:8080; then
  exit 1
fi
DESKTOP_TUNNEL_PID="$TUNNEL_PID"
echo "デスクトップURL: $TUNNEL_URL"
echo "停止URL: $TUNNEL_URL/stop/$STOP_TOKEN"

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    printf '## Desktop session\n\n'
    printf -- '- Desktop: [Open desktop](%s)\n' "$TUNNEL_URL"
    printf -- '- Stop: [Stop gracefully](%s/stop/%s)\n' "$TUNNEL_URL" "$STOP_TOKEN"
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
  if ! kill -0 "$PROXY_PID" 2>/dev/null; then
    echo "Desktop proxy exited unexpectedly" >&2
    cat "$RUNNER_TEMP/desktop-proxy.log"
    exit 1
  fi
  sleep 5
done

if kill -0 "$DESKTOP_TUNNEL_PID" 2>/dev/null; then
  kill "$DESKTOP_TUNNEL_PID"
fi
wait "$DESKTOP_TUNNEL_PID" 2>/dev/null || true
DESKTOP_TUNNEL_PID=""
