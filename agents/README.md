# Claude Code agents

Always-on VMs on Proxmox running Claude Code's Remote Control, so Claude can work on
machines you own (download, install, reach homelab services) instead of in the cloud.

- **Network:** VLAN 50 "agents", `192.168.50.0/24`. Agents reach the internet, both
  Pi-holes, `https://*.dmitriyr.com` through the proxy, and SSH (port 22) on trusted devices
  so they can send you files. Nothing else: not the router, no other ports on your devices, not IoT, not other servers directly. See
  [`router/agents-vlan.rsc`](../router/agents-vlan.rsc).
- **VMs:** cloned from a Debian 13 cloud-init template. `claude-N` is VM `50N` at
  `192.168.50.(20+N)`. Each starts at boot and has a hardware watchdog.
- **Claude Code:** user `claude` (passwordless sudo, Docker). `claude-agent` is a systemd
  user service running `claude remote-control --permission-mode bypassPermissions` in
  `~/work`: fully autonomous, it never asks before running commands or editing files.
  It restarts automatically on crash and after reboot.
- **Why that's OK here:** the agent can do anything *inside its VM*, so the VM is the
  boundary. It can't reach your devices, the router or other servers (VLAN 50), uses its own
  keys and tokens, and can be rolled back from a Proxmox snapshot. Don't put personal
  credentials on it. Anything it reads from the internet could steer it, so only give it
  access it would be fine to lose.
- **Shared notes:** with `vault_token` set in Semaphore, each agent gets the Obsidian vault
  at `~/vault` and commits its changes under its own name. See [`forgejo/`](../forgejo/README.md).
- **Monitoring:** the Grafana dashboard's **Claude agents** section shows each VM's
  status, whether Claude Code is running and signed in, its version and restarts.

## One-time setup

1. **Proxmox bridge.** Node → System → Network → `vmbr0` → tick **VLAN aware** →
   **Apply Configuration**. Existing VMs and containers keep working; untagged traffic
   stays on VLAN 30.
2. **Router.** Apply [`router/agents-vlan.rsc`](../router/agents-vlan.rsc).
3. **Template.** In the Proxmox shell:
   ```bash
   curl -fsSLO https://raw.githubusercontent.com/DmitriyRogo/homelab/main/agents/proxmox/create-template.sh
   ANSIBLE_PUBKEY='ssh-ed25519 AAAA...' bash create-template.sh
   ```
   Use the same `ansible.pub` line that's on the other servers.

## Add an agent

1. In the Proxmox shell: `bash new-agent.sh 1` (fetch it like the template script).
2. Make sure it's in the `agents` group in [`ansible/inventory.yml`](../ansible/inventory.yml)
   (`claude-1` and `claude-2` are already there).
3. In Semaphore, run **Claude agents: setup**, then **Monitoring: setup** (adds it to
   Prometheus).
4. **Sign in once.** Give `ansible` a password (Proxmox: VM → Cloud-Init → Password →
   Regenerate Image → reboot; then `ssh-keygen -R <ip>` on your laptop, since the host key
   changes). Then `ssh ansible@192.168.50.2N` from a terminal and:
   ```bash
   sudo -iu claude
   cd ~/work && claude              # sign in, trust the folder, then /exit
   claude remote-control --permission-mode bypassPermissions   # accept the prompts, then Ctrl+C
   systemctl --user start claude-agent
   ```
   From then on it shows up in the Claude app under Remote Control and stays running.

## Handy commands (as `claude` on the VM)

```bash
systemctl --user status claude-agent      # is it running?
journalctl --user -u claude-agent -f      # its output
systemctl --user restart claude-agent     # restart it
```

Before trying something risky on an agent, take a snapshot in Proxmox (VM → Snapshots)
so you can roll back.
