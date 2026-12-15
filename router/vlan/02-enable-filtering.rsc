# Phase 2: turn VLANs on for clients. Servers and Pi-hole stay on 192.168.200.x
# (VLAN 1) until phase 3, so DNS and the homelab keep working throughout.
#
# Before running:
#   - Pi-hole: Settings -> DNS -> Interface settings -> "Permit all origins".
#   - Cabling as planned in your local network map, so each port carries one zone.
#
# Run 2a in Safe Mode (Ctrl-X in the terminal). If the session drops, the router
# undoes everything on its own.

# --- 2a: filtering on, ports that you're NOT connected through ------------------
/interface bridge port
set [find interface=ether2] pvid=1
set [find interface=ether3] pvid=1
set [find interface=ether4] pvid=20
set [find interface=ether5] pvid=1
/interface bridge set bridge vlan-filtering=yes
# Check you still have the session, then leave Safe Mode (Ctrl-X again).
# Restart any access point behind a re-tagged port so its clients renew DHCP.

# --- 2b: Wi-Fi and your PC onto trusted (no Safe Mode: this drops your session) --
/interface bridge port
set [find interface=wifi1] pvid=10
set [find interface=wifi2] pvid=10
set [find interface=ether2] pvid=10
/interface wifi disable wifi1,wifi2
/interface wifi enable wifi1,wifi2
# Wi-Fi clients reconnect into 192.168.10.x, or the VLAN their access-list
# rule names. On a wired Linux PC, renew the address:
#   nmcli device reapply <interface>     (or unplug and replug the cable)
# Winbox to the router then works at 192.168.10.1.
