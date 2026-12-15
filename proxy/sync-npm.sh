#!/usr/bin/env bash
# Make Nginx Proxy Manager's proxy hosts match hosts.txt: create missing hosts, and
# update the forward address of existing ones that differ. Hosts not in the file are
# left alone. Uses the *.dmitriyr.com certificate already in NPM.
#
# Usage:
#   NPM_EMAIL=you@example.com ./sync-npm.sh
#   (prompts for the NPM password; set DRY_RUN=1 to only print what it would do)
set -euo pipefail

NPM_URL="${NPM_URL:-https://npm.dmitriyr.com}"
[[ "$NPM_URL" == https://* || -n "${ALLOW_HTTP:-}" ]] || { echo "NPM_URL must be https:// (set ALLOW_HTTP=1 to override)" >&2; exit 1; }
HOSTS_FILE="${HOSTS_FILE:-$(dirname "$0")/hosts.txt}"
CERT_DOMAIN="${CERT_DOMAIN:-*.dmitriyr.com}"
: "${NPM_EMAIL:?set NPM_EMAIL to your NPM login email}"
command -v jq >/dev/null || { echo "jq is required" >&2; exit 1; }

if [[ -z "${NPM_PASSWORD:-}" ]]; then
  read -rsp "NPM password for $NPM_EMAIL: " NPM_PASSWORD; echo
fi

token=$(PW="$NPM_PASSWORD" jq -n --arg i "$NPM_EMAIL" '{identity:$i, secret:env.PW}' |
  curl -fsS -H 'Content-Type: application/json' -d @- "$NPM_URL/api/tokens" | jq -r .token)
api() { curl -fsS -H @<(printf 'Authorization: Bearer %s\n' "$token") -H 'Content-Type: application/json' "$@"; }

cert_id=$(api "$NPM_URL/api/nginx/certificates" |
  jq --arg d "$CERT_DOMAIN" '[.[] | select(.domain_names | index($d))][0].id // empty')
[[ -n "$cert_id" ]] || { echo "No certificate for $CERT_DOMAIN found in NPM" >&2; exit 1; }
echo "Using certificate #$cert_id ($CERT_DOMAIN)"

hosts_json=$(api "$NPM_URL/api/nginx/proxy-hosts")

grep -vE '^\s*(#|$)' "$HOSTS_FILE" | while read -r fqdn scheme host port ws; do
  current=$(jq -c --arg d "$fqdn" '[.[] | select(.domain_names | index($d))][0] // empty' <<<"$hosts_json")
  if [[ -n "$current" ]]; then
    id=$(jq -r .id <<<"$current")
    have=$(jq -r '"\(.forward_scheme)://\(.forward_host):\(.forward_port)"' <<<"$current")
    want="$scheme://$host:$port"
    if [[ "$have" == "$want" ]]; then echo "ok     $fqdn -> $want"; continue; fi
    patch=$(jq -n --arg s "$scheme" --arg h "$host" --argjson p "$port" \
      '{forward_scheme: $s, forward_host: $h, forward_port: $p}')
    if [[ -n "${DRY_RUN:-}" ]]; then
      echo "would update $fqdn: $have -> $want"
    else
      api -X PUT -d "$patch" "$NPM_URL/api/nginx/proxy-hosts/$id" >/dev/null
      echo "update $fqdn: $have -> $want"
    fi
    continue
  fi
  body=$(jq -n --arg d "$fqdn" --arg s "$scheme" --arg h "$host" --argjson p "$port" \
    --argjson c "$cert_id" --argjson w "$([[ $ws == yes ]] && echo true || echo false)" '{
      domain_names: [$d], forward_scheme: $s, forward_host: $h, forward_port: $p,
      certificate_id: $c, ssl_forced: true, http2_support: true, hsts_enabled: false,
      block_exploits: true, allow_websocket_upgrade: $w, caching_enabled: false,
      access_list_id: 0, advanced_config: "", locations: [], meta: {}
    }')
  if [[ -n "${DRY_RUN:-}" ]]; then
    echo "would create $fqdn -> $scheme://$host:$port"
  else
    api -X POST -d "$body" "$NPM_URL/api/nginx/proxy-hosts" >/dev/null
    echo "create $fqdn -> $scheme://$host:$port"
  fi
done
