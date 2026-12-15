#!/usr/bin/env bash
# Copy the primary Pi-hole's config to the replica one section at a time and print
# Pi-hole's own error message for any section it rejects. Same sections nebula-sync syncs.
# Usage: dns/nebula-sync/diagnose-config.sh [primary-ip] [replica-ip]
# Prompts for both app passwords; they never appear on the command line.
set -euo pipefail
PRIMARY="${1:-192.168.30.53}"
REPLICA="${2:-192.168.30.54}"
SECTIONS=(dns resolver database misc)

login() { # host -> prints sid
  local host=$1 pw body
  read -rsp "App password for $host: " pw; echo >&2
  body=$(PW="$pw" jq -n '{password: env.PW}')
  curl -sk -m10 -X POST "https://$host/api/auth" -H 'Content-Type: application/json' \
    --data-binary @- <<<"$body" | jq -r '.session.sid // empty'
}
api() { # host sid method path [body on stdin]
  local host=$1 sid=$2 method=$3 path=$4
  [[ "$sid" =~ ^[A-Za-z0-9+/=_-]+$ ]] || { echo "login failed for $host" >&2; exit 1; }
  curl -sk -m30 -X "$method" "https://$host$path" -H 'Content-Type: application/json' \
    -H @<(printf 'X-FTL-SID: %s\n' "$sid") -w '\n%{http_code}' "${@:5}"
}
logout() { api "$1" "$2" DELETE /api/auth >/dev/null || true; }

psid=$(login "$PRIMARY"); rsid=$(login "$REPLICA")
trap 'logout "$PRIMARY" "$psid"; logout "$REPLICA" "$rsid"' EXIT

config=$(api "$PRIMARY" "$psid" GET /api/config | sed '$d')
for s in "${SECTIONS[@]}"; do
  body=$(jq --arg s "$s" '{config: {($s): .config[$s]}}' <<<"$config")
  resp=$(api "$REPLICA" "$rsid" PATCH /api/config --data-binary @- <<<"$body")
  code=$(tail -n1 <<<"$resp")
  if [[ "$code" == 200 ]]; then
    echo "$s: copied"
  else
    echo "$s: REJECTED (HTTP $code)"
    sed '$d' <<<"$resp" | jq '.error' 2>/dev/null || sed '$d' <<<"$resp"
  fi
done
