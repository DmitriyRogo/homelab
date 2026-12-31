# VLAN 50 "agents": always-on Claude Code VMs on Proxmox.
# They may reach the internet, both Pi-holes and the web services behind Nginx Proxy
# Manager (https://*.dmitriyr.com on 192.168.30.11). Nothing else: not the router's admin,
# not trusted devices, not IoT, not the servers VLAN directly.
# Trusted devices and the servers VLAN (Semaphore/Ansible, Prometheus) can still reach them.
#
# Proxmox is on ether3. Its port keeps VLAN 30 untagged (Proxmox itself and every existing
# guest) and also carries VLAN 50 tagged for agent VMs, so tick "VLAN aware" on vmbr0 in
# Proxmox first (see agents/README.md).
#
# Undo everything:
#   /ip firewall filter remove [find comment~"^agents:"]
#   /ip dhcp-server remove [find name=dhcp-agents]; /ip dhcp-server network remove [find comment="agents"]
#   /ip pool remove [find name=pool-agents]; /interface list member remove [find list=AGENTS]
#   /interface list remove [find name=AGENTS]; /ip address remove [find interface=vlan50-agents]
#   /interface vlan remove [find name=vlan50-agents]; /interface bridge vlan remove [find vlan-ids=50]

# --- 1. The VLAN, carried tagged to Proxmox on ether3 -------------------------
/interface bridge vlan add bridge=bridge vlan-ids=50 tagged=bridge,ether3 comment="agents"
/interface vlan add name=vlan50-agents vlan-id=50 interface=bridge
/ip address add address=192.168.50.1/24 interface=vlan50-agents comment="agents"
/interface list add name=AGENTS
/interface list member add list=AGENTS interface=vlan50-agents

# --- 2. DHCP (agent VMs use static addresses .21-.99; the pool is for anything else)
/ip pool add name=pool-agents ranges=192.168.50.100-192.168.50.200
/ip dhcp-server add name=dhcp-agents interface=vlan50-agents address-pool=pool-agents lease-time=1d
/ip dhcp-server network add address=192.168.50.0/24 gateway=192.168.50.1 \
    dns-server=192.168.30.53,192.168.30.54 comment="agents"

# --- 3. Router: DHCP only (no admin access; agents are not in the LAN list) ---
/ip firewall filter add chain=input action=accept protocol=udp dst-port=67 in-interface-list=AGENTS \
    comment="agents: dhcp"
/ip firewall filter move [find comment="agents: dhcp"] destination=[find comment="defconf: drop all not coming from LAN"]

# --- 4. Forwarding. Pi-hole DNS is already allowed for everyone by the "all: Pi-hole DNS" rules.
/ip firewall filter
add chain=forward action=accept in-interface-list=AGENTS dst-address=192.168.30.11 protocol=tcp \
    dst-port=80,443 comment="agents: web services via the proxy"
add chain=forward action=accept in-interface-list=AGENTS out-interface-list=WAN comment="agents: internet"
add chain=forward action=accept protocol=tcp dst-port=22 in-interface-list=AGENTS out-interface-list=TRUSTED comment="agents: ssh to trusted"
add chain=forward action=drop in-interface-list=AGENTS comment="agents: nothing else"
