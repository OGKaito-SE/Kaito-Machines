#!/usr/bin/env bash
# Zankyo-VM: expose the Dockur Windows host port 3389 on Linux runners.
# MODE is $ACCESS: tailscale (private, default) | bore (public, no token)
# | ngrok (public, needs NGROK_AUTH_TOKEN secret).
# bore.pub is a free relay with no SLA and known outages: if bore is
# unreachable after retries, fall back to tailscale, then ngrok, when
# their secrets are set, instead of failing the whole session.
set -euo pipefail

log() { printf '[%s UTC] [access] %s\n' "$(date -u +%H:%M:%S)" "$*"; }

MODE="$(printf '%s' "${ACCESS:-tailscale}" | tr '[:upper:]' '[:lower:]')"
LOCAL_PORT=3389
WORK="$GITHUB_WORKSPACE/.access"
mkdir -p "$WORK" "$GITHUB_WORKSPACE/out"

write_status() {
  local address="$1"
  local hostport="${address##*:}"
  local host="${address%:*}"
  local expiry
  expiry="$(date -u -d "+${DUR:-360} minutes" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u +%Y-%m-%dT%H:%M:%SZ)"
  if command -v jq >/dev/null 2>&1; then
    jq -n \
      --arg mode "$MODE" --arg address "$address" --arg host "$host" \
      --argjson port "$hostport" --arg user "${RDP_USER:-zankyo}" \
      --arg run "${GITHUB_RUN_ID:-}" --argjson rid "${GITHUB_RUN_ID:-0}" \
      --arg expires "$expiry" \
      '{
        active: true,
        mode: "windows-11-dockur",
        run_id: $rid,
        rdp_user: $user,
        access: {
          mode: $mode,
          tunnel: { status: "ok", address: $address, host: $host, port: $port }
        },
        expires_utc: $expires
      }' >"$GITHUB_WORKSPACE/out/rdp-status.json"
  else
    log "WARN: jq not found; $GITHUB_WORKSPACE/out/rdp-status.json was not written (status publish will skip)."
  fi
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    {
      echo "### RDP access ready ($MODE)"
      echo "- Address: $address"
      echo "- Username: ${RDP_USER:-zankyo}"
      echo "- Password: the RDP_PASSWORD secret (never printed here)"
    } >>"$GITHUB_STEP_SUMMARY"
  fi
  log "Access ready: $address (mode=$MODE, local port $LOCAL_PORT)"
}

# X.224 handshake probe (bare TCP connect answers via the Docker proxy
# even while the guest is still installing).
tcp_ready() {
  python3 -c '
import socket, sys
try:
    s = socket.create_connection(("127.0.0.1", 3389), timeout=3)
    s.sendall(bytes.fromhex("030000130ee000000000000100080003000000"))
    d = s.recv(64)
    s.close()
    sys.exit(0 if len(d) >= 6 and d[0] == 3 and d[1] == 0 and d[5] in (0xD0, 0xCF) else 1)
except Exception:
    sys.exit(1)
' 2>/dev/null
}

# Bore install: pinned v0.6.0 binary first (the previous "latest release"
# grep required "linux" BEFORE "x86_64" in the URL, but the asset is
# bore-v0.6.0-x86_64-unknown-linux-musl.tar.gz, so it never matched and
# always fell through to a slow cargo build). Latest-release lookup and
# cargo remain as fallbacks. Sets BIN; returns non-zero on failure.
install_bore() {
  BIN="$WORK/bore"
  [ -x "$BIN" ] && return 0
  local url="https://github.com/ekzhang/bore/releases/download/v0.6.0/bore-v0.6.0-x86_64-unknown-linux-musl.tar.gz"
  local bore_sha256="e484d1e3acba77169b773f31a5bfb34192d4b660f44a094a658a2522cd2270f7"
  log "Downloading bore v0.6.0 (pinned x86_64-linux-musl, SHA256 verified)..."
  if curl -fsSL --retry 3 "$url" -o "$WORK/bore.tar.gz" \
      && printf '%s  %s\n' "$bore_sha256" "$WORK/bore.tar.gz" | sha256sum -c - >/dev/null 2>&1 \
      && tar -xzf "$WORK/bore.tar.gz" -C "$WORK" && [ -x "$BIN" ]; then
    return 0
  fi
  log "WARN: pinned bore download failed; trying latest release asset..."
  url="$(curl -fsSL https://api.github.com/repos/ekzhang/bore/releases/latest 2>/dev/null \
    | grep -o '"browser_download_url": *"[^"]*x86_64[^"]*linux[^"]*\.tar\.gz"' \
    | head -n1 | cut -d'"' -f4 || true)"
  if [ -n "$url" ] && curl -fsSL "$url" -o "$WORK/bore.tar.gz" \
      && tar -xzf "$WORK/bore.tar.gz" -C "$WORK" && [ -x "$BIN" ]; then
    return 0
  fi
  log "WARN: release download failed; falling back to cargo install bore-cli (slow)..."
  cargo install bore-cli || return 1
  BIN="$(find "$HOME/.cargo/bin" -name bore -type f | head -n1)"
  [ -n "$BIN" ] && [ -x "$BIN" ]
}

# Reachability probe for bore.pub:7835 (the bore control port). Logs why a
# bore attempt is likely to fail (DNS vs TCP timeout); informative only -
# the bore binary is still tried on every attempt.
bore_probe() {
  local ip
  ip="$(getent hosts bore.pub 2>/dev/null | awk '{print $1; exit}' || true)"
  if [ -z "$ip" ]; then
    log "bore probe: DNS lookup for bore.pub failed"
    return 1
  fi
  if timeout 5 bash -c ": >/dev/tcp/bore.pub/7835" 2>/dev/null; then
    log "bore probe: bore.pub:7835 reachable ($ip)"
    return 0
  fi
  log "bore probe: bore.pub:7835 TCP connect failed/timed out ($ip) - bore.pub outage or runner egress issue"
  return 1
}

# Bore connection: up to 5 attempts with backoff (bore.pub has outages).
# Returns 1 instead of exiting so the caller can fall back to another mode.
try_bore() {
  local attempt addr pid delay
  local bore_attempts=5
  local -a port_args=()
  if [ -n "${PUBLIC_PORT:-}" ]; then port_args=(--port "$PUBLIC_PORT"); fi
  for attempt in $(seq 1 "$bore_attempts"); do
    bore_probe || true
    nohup "$BIN" local "$LOCAL_PORT" --to bore.pub ${port_args[@]+"${port_args[@]}"} \
      >"$WORK/bore.log" 2>&1 &
    pid=$!
    printf '%s' "$pid" >"$WORK/bore.pid"
    addr=""
    for _ in $(seq 1 15); do
      kill -0 "$pid" 2>/dev/null || break
      addr="$(grep -Eo 'bore\.pub:[0-9]+' "$WORK/bore.log" 2>/dev/null | head -n1 || true)"
      # Require the process still alive: bore's own connect-error line
      # ("could not connect to bore.pub:7835") matches the address pattern,
      # so a just-exited process must not count as success.
      if [ -n "$addr" ] && kill -0 "$pid" 2>/dev/null; then break; fi
      addr=""
      sleep 2
    done
    if [ -n "$addr" ]; then
      write_status "$addr"
      return 0
    fi
    log "bore attempt $attempt/$bore_attempts failed. Log:"
    cat "$WORK/bore.log" 2>/dev/null || true
    kill "$pid" 2>/dev/null || true
    if [ "$attempt" -lt "$bore_attempts" ]; then
      delay=$((attempt * 15))
      log "Retrying bore in ${delay}s..."
      sleep "$delay"
    fi
  done
  return 1
}

# Chained fallback: only when bore already failed over to tailscale
# (BORE_FALLBACK_CHAIN=1) may a tailscale failure continue to ngrok, instead
# of dying. A primary access=tailscale dispatch never sets the flag, so it
# still fails closed rather than silently becoming public via ngrok.
fallback_to_ngrok_or_exit() {
  local reason="$1"
  if [ "${BORE_FALLBACK_CHAIN:-}" = "1" ] && [ -n "${NGROK_AUTH_TOKEN:-}" ]; then
    log "WARN: $reason; falling back to ACCESS=ngrok (public)."
    ACCESS=ngrok
    export ACCESS
    exec bash "$0"
  fi
  log "ERROR: $reason"
  exit 1
}

case "$MODE" in
  tailscale)
    [ -n "${TAILSCALE_AUTH_KEY:-}" ] || fallback_to_ngrok_or_exit "TAILSCALE_AUTH_KEY secret missing."
    if ! command -v tailscale >/dev/null 2>&1; then
      # Pinned static tarball + SHA256 (no curl|sh). Bump deliberately -
      # the weekly upstream drift check flags newer Tailscale releases.
      TAILSCALE_VERSION="1.106.6"
      TAILSCALE_SHA256="c5913f5e0ffe507759df6bdc318c6668b808dd798dd48ccdb085403c3b702eb7"
      log "Installing Tailscale $TAILSCALE_VERSION (pinned static tarball, SHA256 verified)..."
      if ! curl -fsSL --retry 3 "https://pkgs.tailscale.com/stable/tailscale_${TAILSCALE_VERSION}_amd64.tgz" -o "$WORK/tailscale.tgz"; then
        fallback_to_ngrok_or_exit "Tailscale download failed"
      fi
      printf '%s  %s\n' "$TAILSCALE_SHA256" "$WORK/tailscale.tgz" | sha256sum -c - >/dev/null \
        || fallback_to_ngrok_or_exit "Tailscale download SHA256 mismatch (pinned asset changed?); refusing unverified binary"
      tar -xzf "$WORK/tailscale.tgz" -C "$WORK"
      sudo install -m 0755 "$WORK/tailscale_${TAILSCALE_VERSION}_amd64/tailscale" /usr/local/bin/tailscale
      sudo install -m 0755 "$WORK/tailscale_${TAILSCALE_VERSION}_amd64/tailscaled" /usr/local/bin/tailscaled
      sudo mkdir -p /var/run/tailscale /var/lib/tailscale
      sudo tailscaled --tun=userspace-networking \
        --socket=/var/run/tailscale/tailscaled.sock \
        --state=/var/lib/tailscale/tailscaled.state >"$WORK/tailscaled.log" 2>&1 &
      TS_UP=0
      for _ in $(seq 1 15); do
        [ -S /var/run/tailscale/tailscaled.sock ] && { TS_UP=1; break; }
        sleep 1
      done
      [ "$TS_UP" = "1" ] || fallback_to_ngrok_or_exit "tailscaled failed to start (see .access/tailscaled.log)"
    fi
    HN="${VM_HOSTNAME:-zankyodockur}"
    HN="$(printf '%s' "$HN" | tr -cd 'A-Za-z0-9-' | cut -c1-60)"
    [ -n "$HN" ] || HN="zankyodockur"
    if ! sudo tailscale up --auth-key="$TAILSCALE_AUTH_KEY" --hostname="$HN" \
      --accept-dns=false --accept-routes=false --timeout=90s; then
      fallback_to_ngrok_or_exit "tailscale up failed"
    fi
    IP=""
    for _ in $(seq 1 30); do
      IP="$(tailscale ip -4 2>/dev/null | head -n1 || true)"
      case "$IP" in 100.*) break ;; *) IP="" ;; esac
      sleep 2
    done
    [ -n "$IP" ] || fallback_to_ngrok_or_exit "no tailnet IPv4 (100.x) reported."
    write_status "$IP:$LOCAL_PORT"
    ;;

  bore)
    # Retry bore a few times, then fall back instead of losing the whole
    # session. Re-exec-ing with ACCESS=<fallback> reuses the existing
    # tailscale/ngrok blocks above unchanged, and write_status then
    # reports the mode actually used.
    if install_bore && try_bore; then
      :
    elif [ -n "${TAILSCALE_AUTH_KEY:-}" ]; then
      log "WARN: bore.pub unreachable; falling back to ACCESS=tailscale (private), then ngrok if tailscale fails."
      ACCESS=tailscale
      BORE_FALLBACK_CHAIN=1
      export ACCESS BORE_FALLBACK_CHAIN
      exec bash "$0"
    elif [ -n "${NGROK_AUTH_TOKEN:-}" ]; then
      log "WARN: bore.pub unreachable; falling back to ACCESS=ngrok (public)."
      ACCESS=ngrok
      export ACCESS
      exec bash "$0"
    else
      log "ERROR: bore failed after retries and no fallback secret is set (TAILSCALE_AUTH_KEY / NGROK_AUTH_TOKEN)."
      exit 1
    fi
    ;;

  ngrok)
    [ -n "${NGROK_AUTH_TOKEN:-}" ] || { log "ERROR: NGROK_AUTH_TOKEN secret missing (needed for ngrok mode)."; exit 1; }
    BIN="$WORK/ngrok"
    if [ ! -x "$BIN" ]; then
      # Current official ngrok channel (the old bNyj1mQardw channel now 404s).
      # SHA256 is pinned for the current stable build and fails closed on
      # mismatch - bump NGROK_SHA256 when ngrok ships a new stable build.
      NGROK_SHA256="cdbf5c546bab1fd53cfe7444e6e58784ea5247d489ee3c1f57da18c3dcf69836"
      curl -fsSL --retry 3 https://bin.equinox.io/c/bNyj1mQVY4c/ngrok-v3-stable-linux-amd64.tgz \
        -o "$WORK/ngrok.tgz"
      printf '%s  %s\n' "$NGROK_SHA256" "$WORK/ngrok.tgz" | sha256sum -c - >/dev/null \
        || { log "ERROR: ngrok download SHA256 mismatch (stable channel changed?); refusing to run an unverified binary."; exit 1; }
      tar -xzf "$WORK/ngrok.tgz" -C "$WORK"
    fi
    "$BIN" config add-authtoken "$NGROK_AUTH_TOKEN" >/dev/null
    nohup "$BIN" tcp "$LOCAL_PORT" >"$WORK/ngrok.log" 2>&1 &
    echo $! >"$WORK/ngrok.pid"
    ADDR=""
    for _ in $(seq 1 60); do
      NGROK_JSON="$(curl -fsS http://127.0.0.1:4040/api/tunnels 2>/dev/null || true)"
      if command -v jq >/dev/null 2>&1; then
        ADDR="$(printf '%s' "$NGROK_JSON" | jq -r '.tunnels[0].public_url' 2>/dev/null || true)"
      else
        ADDR="tcp://$(printf '%s' "$NGROK_JSON" | grep -o '"public_url":"tcp://[^"]*"' | head -n1 \
          | sed 's/.*tcp:\/\///; s/"$//' || true)"
      fi
      case "$ADDR" in tcp://*) ADDR="${ADDR#tcp://}" ;; null) ADDR="" ;; esac
      [ -n "$ADDR" ] && break
      sleep 2
    done
    [ -n "$ADDR" ] || { log "ERROR: ngrok did not report a tunnel. Log:"; cat "$WORK/ngrok.log"; exit 1; }
    write_status "$ADDR"
    ;;

  *)
    log "ERROR: unknown ACCESS mode '$MODE' (expected tailscale|bore|ngrok)."
    exit 1
    ;;
esac

tcp_ready || log "WARN: local port $LOCAL_PORT not answering yet (guest may still be booting)."
