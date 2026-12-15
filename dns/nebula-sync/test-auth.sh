#!/usr/bin/env bash
# Check that a Pi-hole accepts a password over its API, the same way nebula-sync logs in.
# Usage: dns/nebula-sync/test-auth.sh 192.168.30.53   (prompts for the password; nothing is printed or saved)
set -euo pipefail
host="${1:?usage: $0 <pihole-ip>}"
read -rsp "Password for $host: " pw; echo
# Keep the password out of process arguments (visible in ps): pass it via env and stdin.
body=$(PW="$pw" jq -n '{password: env.PW}')
resp=$(curl -sk -m10 -w '\n%{http_code}' -X POST "https://$host/api/auth" -H 'Content-Type: application/json' --data-binary @- <<<"$body")
code=$(tail -n1 <<<"$resp")
json=$(sed '$d' <<<"$resp")
echo "HTTP $code"
jq '{valid: .session.valid, totp: .session.totp, message: .session.message, error: .error}' <<<"$json" 2>/dev/null || echo "$json"
sid=$(jq -r '.session.sid // empty' <<<"$json" 2>/dev/null)
# Log the test session out again so it doesn't take up one of Pi-hole's API seats.
if [[ "$sid" =~ ^[A-Za-z0-9+/=_-]+$ ]]; then
  curl -sk -m5 -o /dev/null -X DELETE "https://$host/api/auth" -H @<(printf 'X-FTL-SID: %s\n' "$sid") || true
fi
