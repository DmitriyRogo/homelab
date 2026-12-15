# Phase 3: move Pi-hole, Proxmox and its guests to VLAN 30 (192.168.30.0/24).
# Plan for ~15 minutes when the homelab and DNS blink.
#
# Before running, in the Proxmox UI:
#   System -> Network -> vmbr0: IPv4 192.168.30.10/24, gateway 192.168.30.1.
#   Click "Apply Configuration". The UI goes away until the ether3 line below runs.
#   Also update /etc/hosts on pve (the "pve" line) to 192.168.30.10.

# DNS: everything points at Pi-hole's new address
/ip firewall address-list set [find list=pihole] address=192.168.30.53
/ip dhcp-server network
set [find address=192.168.10.0/24] dns-server=192.168.30.53,94.140.14.14
set [find address=192.168.20.0/24] dns-server=192.168.30.53,94.140.14.14
set [find address=192.168.30.0/24] dns-server=192.168.30.53,94.140.14.14
set [find address=192.168.40.0/24] dns-server=192.168.30.53,94.140.14.14
set [find address=192.168.200.0/24] dns-server=192.168.30.53,8.8.8.8
/ip dns set servers=192.168.30.53

# Ports
/interface bridge port
set [find interface=ether3] pvid=30
set [find interface=ether5] pvid=30

# Old reservations on the 192.168.200.x network
/ip dhcp-server lease remove [find server=defconf dynamic=no]

# Then:
#   - Reboot the Raspberry Pi (Pi-hole comes back as 192.168.30.53).
#   - In Proxmox (now at 192.168.30.10) reboot each guest, or run
#     "dhclient -r && dhclient" inside it, so each picks up its reserved 192.168.30.x.
#   - Renew DHCP on phones and PCs so they get the new DNS server.
