#!/usr/bin/env bash
# Build the golden template for Claude Code agent VMs. Run once in the Proxmox shell
# (Datacenter -> your node -> Shell). Safe to re-run: it rebuilds the template.
#
#   ANSIBLE_PUBKEY='ssh-ed25519 AAAA...' bash create-template.sh
#
# The template is a bare Debian 13 cloud image on VLAN 50 with the "ansible" user and key.
# Everything else (Claude Code, the always-on service, monitoring) is installed by
# ansible/playbooks/claude-agent.yml, so the template rarely needs rebuilding.
set -euo pipefail

TEMPLATE_ID=${TEMPLATE_ID:-9000}
STORAGE=${STORAGE:-local-lvm}           # where VM disks live (Datacenter -> Storage)
BRIDGE=${BRIDGE:-vmbr0}
DISK_SIZE=${DISK_SIZE:-32G}
IMAGE_URL=https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2
: "${ANSIBLE_PUBKEY:?set ANSIBLE_PUBKEY to the contents of your ansible.pub}"

if ! grep -A3 "iface ${BRIDGE}" /etc/network/interfaces | grep -q "bridge-vlan-aware yes"; then
  echo "${BRIDGE} is not VLAN aware. In Proxmox: node -> System -> Network -> ${BRIDGE} -> tick 'VLAN aware' -> Apply Configuration." >&2
  exit 1
fi

work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
echo "Downloading Debian 13 cloud image..."
curl -fL --progress-bar -o "$work/debian.qcow2" "$IMAGE_URL"
printf '%s\n' "$ANSIBLE_PUBKEY" > "$work/key.pub"

if qm status "$TEMPLATE_ID" >/dev/null 2>&1; then
  echo "Removing the old template $TEMPLATE_ID"
  qm destroy "$TEMPLATE_ID" --purge
fi

qm create "$TEMPLATE_ID" --name claude-agent-template --ostype l26 \
  --cores 2 --memory 4096 --balloon 2048 --cpu host \
  --net0 "virtio,bridge=${BRIDGE},tag=50" \
  --scsihw virtio-scsi-single \
  --scsi0 "${STORAGE}:0,import-from=$work/debian.qcow2,discard=on,ssd=1" \
  --ide2 "${STORAGE}:cloudinit" --boot order=scsi0 \
  --serial0 socket --vga serial0 --agent enabled=1 \
  --watchdog model=i6300esb,action=reset \
  --onboot 1 --tags claude-agent
qm disk resize "$TEMPLATE_ID" scsi0 "$DISK_SIZE"
qm set "$TEMPLATE_ID" --ciuser ansible --sshkeys "$work/key.pub" \
  --nameserver "192.168.30.53 192.168.30.54" --ciupgrade 1 \
  --ipconfig0 ip=dhcp
qm template "$TEMPLATE_ID"
echo "Template $TEMPLATE_ID ready. Create agents with new-agent.sh."
