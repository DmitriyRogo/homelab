#!/usr/bin/env bash
# Clone a new agent VM from the template and start it. Run in the Proxmox shell.
#
#   bash new-agent.sh <number>        e.g. 1  ->  VM 501 "claude-1" at 192.168.50.21
#
# Then add it to ansible/inventory.yml (group "agents") and run "Claude agents: setup".
set -euo pipefail

n=${1:?usage: new-agent.sh <number>}
TEMPLATE_ID=${TEMPLATE_ID:-9000}
VMID=${VMID:-$((500 + n))}
NAME=claude-$n
IP=192.168.50.$((20 + n))
MEMORY=${MEMORY:-8192}

qm clone "$TEMPLATE_ID" "$VMID" --name "$NAME" --full
qm set "$VMID" --memory "$MEMORY" --balloon $((MEMORY / 2)) \
  --ipconfig0 "ip=${IP}/24,gw=192.168.50.1"
qm start "$VMID"
echo "$NAME (VM $VMID) is starting at $IP"
