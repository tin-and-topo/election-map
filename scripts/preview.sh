#!/usr/bin/env bash
# Build the VoteReady site and serve dist/ on port 8080.
# Pass --background to detach, which the dev container uses on start.
# Stops only this repository's preview server.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

PORT="${PORT:-8080}"
HOST="${HOST:-0.0.0.0}"
PID_FILE="${TMPDIR:-/tmp}/election-map-preview.pid"
LOG_FILE="${TMPDIR:-/tmp}/election-map-preview.log"
SERVER="$ROOT/scripts/preview-server.mjs"

bash "$ROOT/scripts/setup.sh"
REQUIRED="$(tr -d '[:space:]' < "$ROOT/.nvmrc")"
if [[ -x "$HOME/.local/node-v${REQUIRED}/bin/node" ]]; then
  export PATH="$HOME/.local/node-v${REQUIRED}/bin:$HOME/.local/bin:$PATH"
fi

preview_pid() {
  if [[ -f "$PID_FILE" ]]; then
    tr -d '[:space:]' < "$PID_FILE"
  fi
}

cmdline_of() {
  local pid="$1"
  if [[ -r "/proc/$pid/cmdline" ]]; then
    tr '\0' ' ' < "/proc/$pid/cmdline"
  fi
}

is_our_preview() {
  local pid="$1"
  local cmd
  [[ -n "$pid" ]] || return 1
  kill -0 "$pid" >/dev/null 2>&1 || return 1
  cmd="$(cmdline_of "$pid")"
  [[ "$cmd" == *"$SERVER"* ]]
}

listener_pid() {
  local pid=""
  if command -v ss >/dev/null 2>&1; then
    pid="$(ss -ltnp "sport = :${PORT}" 2>/dev/null | awk 'NR>1 { if (match($0, /pid=[0-9]+/)) { print substr($0, RSTART+4, RLENGTH-4); exit } }')"
  fi
  if [[ -z "$pid" ]] && command -v lsof >/dev/null 2>&1; then
    pid="$(lsof -nP -iTCP:"$PORT" -sTCP:LISTEN -t 2>/dev/null | head -n 1 || true)"
  fi
  if [[ -z "$pid" ]] && command -v fuser >/dev/null 2>&1; then
    pid="$(fuser "${PORT}/tcp" 2>/dev/null | awk '{print $1; exit}')"
  fi
  printf '%s' "$pid"
}

preview_healthy() {
  local pid="$1"
  local headers
  headers="$(curl -fsSI --max-time 2 "http://127.0.0.1:${PORT}/" | tr -d '\r' || true)"
  printf '%s\n' "$headers" | grep -qi '^X-Election-Map-Preview: election-map$' || return 1
  printf '%s\n' "$headers" | grep -qi "^X-Election-Map-Preview-Pid: ${pid}$"
}

stop_pid() {
  local pid="$1"
  if is_our_preview "$pid"; then
    kill "$pid" >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      if ! kill -0 "$pid" >/dev/null 2>&1; then
        break
      fi
      sleep 0.1
    done
  fi
}

stop_our_preview() {
  local pid listener
  pid="$(preview_pid)"
  stop_pid "$pid"

  listener="$(listener_pid)"
  if [[ -n "$listener" ]]; then
    if is_our_preview "$listener"; then
      stop_pid "$listener"
    else
      echo "Port ${PORT} is already in use by PID ${listener}, which is not this repository's preview server." >&2
      exit 1
    fi
  fi

  rm -f "$PID_FILE"
}

wait_for_preview() {
  local pid="$1"
  for _ in $(seq 1 80); do
    if is_our_preview "$pid" && preview_healthy "$pid"; then
      return 0
    fi
    if ! is_our_preview "$pid"; then
      echo "VoteReady preview failed to start. See ${LOG_FILE}" >&2
      if [[ -f "$LOG_FILE" ]]; then
        cat "$LOG_FILE" >&2
      fi
      return 1
    fi
    sleep 0.25
  done
  echo "VoteReady preview did not become ready on port ${PORT}" >&2
  return 1
}

if [[ "${1:-}" == "--background" ]]; then
  stop_our_preview
  node "$ROOT/scripts/build-site.mjs"
  HOST="$HOST" PORT="$PORT" nohup node "$SERVER" >"$LOG_FILE" 2>&1 &
  pid=$!
  echo "$pid" >"$PID_FILE"
  wait_for_preview "$pid"
  echo "VoteReady preview: http://127.0.0.1:${PORT}/"
  exit 0
fi

node "$ROOT/scripts/build-site.mjs"
exec env HOST="$HOST" PORT="$PORT" node "$SERVER"
