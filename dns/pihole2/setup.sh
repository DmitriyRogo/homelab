#!/usr/bin/env bash
# Run as root inside the new Debian 12 container (Proxmox LXC) that will be the
# secondary Pi-hole. Installs Unbound on 127.0.0.1#5335 like the primary, then
# starts the official Pi-hole installer (interactive).
# The Debian template has no curl, so first run: apt-get update && apt-get install -y curl
set -euo pipefail
apt-get update
apt-get install -y curl unbound
curl -fsSL https://raw.githubusercontent.com/DmitriyRogo/homelab/claude/project-thread-nijm5h/dns/pihole2/unbound-pi-hole.conf \
  -o /etc/unbound/unbound.conf.d/pi-hole.conf
systemctl restart unbound
dig +short example.com @127.0.0.1 -p 5335 || true
echo "Unbound is ready. Starting the Pi-hole installer..."
curl -sSL https://install.pi-hole.net | bash
