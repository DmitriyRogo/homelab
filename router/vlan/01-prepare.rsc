# Phase 1: prepare. Changes no traffic: bridge vlan-filtering is still off,
# so none of these rules, leases or VLAN rows take effect until phase 2.
# Paste in Winbox -> New Terminal.

# --- Zones -------------------------------------------------------------------
/interface list
add name=TRUSTED
add name=IOT
add name=SERVERS
add name=GUEST
/interface list member
add interface=vlan10-trusted list=TRUSTED
add interface=vlan20-iot list=IOT
add interface=vlan30-servers list=SERVERS
add interface=vlan40-guests list=GUEST

# Pi-hole's address in one place, so phase 3 changes one line
/ip firewall address-list
add list=pihole address=192.168.200.180 comment="Pi-hole (moves to 192.168.30.53 in phase 3)"

# --- Firewall: router itself -------------------------------------------------
# IoT and guests may only get DHCP from the router (ICMP is already accepted).
/ip firewall filter
add chain=input action=accept protocol=udp dst-port=67 in-interface-list=IOT comment="iot: dhcp" place-before=[find comment="defconf: drop all not coming from LAN"]
add chain=input action=accept protocol=udp dst-port=67 in-interface-list=GUEST comment="guest: dhcp" place-before=[find comment="defconf: drop all not coming from LAN"]

# --- Firewall: between VLANs (after the defconf established/related accept) --
add chain=forward action=accept protocol=udp dst-port=53 dst-address-list=pihole comment="all: Pi-hole DNS"
add chain=forward action=accept protocol=tcp dst-port=53 dst-address-list=pihole comment="all: Pi-hole DNS"
add chain=forward action=accept in-interface-list=TRUSTED comment="trusted: anywhere"
add chain=forward action=accept in-interface-list=SERVERS out-interface-list=IOT comment="servers -> iot (Home Assistant)"
add chain=forward action=accept in-interface-list=IOT out-interface-list=WAN comment="iot: internet only"
add chain=forward action=accept in-interface-list=GUEST out-interface-list=WAN comment="guest: internet only"
add chain=forward action=drop in-interface-list=IOT comment="iot: nothing else"
add chain=forward action=drop in-interface-list=GUEST comment="guest: nothing else"

# --- Per-device reservations and Wi-Fi VLAN rules --------------------------
# Device MACs are kept out of this public repo. Run your own list next, in the form:
#   /ip dhcp-server lease add server=dhcp-iot mac-address=AA:BB:CC:DD:EE:FF address=192.168.20.10 comment="..."
#   /interface wifi access-list add mac-address=AA:BB:CC:DD:EE:FF action=accept vlan-id=20 comment="..."
# The access-list rule keeps a device on the main SSID but puts it in another
# VLAN, so devices already paired to that SSID don't need re-pairing.

# --- Wi-Fi ---------------------------------------------------------------------
# Guest network. Created disabled: rename the SSID if you like, set a passphrase, then enable it.
/interface wifi datapath
add name=dp-guest bridge=bridge vlan-id=40
/interface wifi
add name=wifi-guest master-interface=wifi1 configuration.ssid="Guest" datapath=dp-guest security.authentication-types=wpa2-psk,wpa3-psk disabled=yes
# /interface wifi set wifi-guest security.passphrase="..." disabled=no

# --- Bridge VLAN table ---------------------------------------------------------
# wifi1/wifi2 are tagged on 20 and 40 so the per-client access-list VLANs work.
# Untagged membership comes from each port's PVID (set in phase 2).
/interface bridge vlan
remove [find vlan-ids=1 dynamic=no]
set [find vlan-ids=10] tagged=bridge untagged=""
set [find vlan-ids=20] tagged=bridge,wifi1,wifi2 untagged=""
set [find vlan-ids=30] tagged=bridge untagged=""
set [find vlan-ids=40] tagged=bridge,wifi1,wifi2 untagged=""

# --- mDNS between trusted, IoT and servers (AirPlay, Hue, Home Assistant) ---
/ip dns set mdns-repeat-ifaces=vlan10-trusted,vlan20-iot,vlan30-servers

# --- Remove the old port 25565 forward (its target host is offline) --------
/ip firewall nat remove [find chain=dstnat dst-port="25565"]
/ip firewall filter remove [find chain=input dst-port="25565"]
