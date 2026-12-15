# IoT privacy: force every IoT device through Pi-hole and stop it going around it.
# Isolation from other VLANs is already done by the zone rules in vlan/01-prepare.rsc
# (IoT may only reach the internet and Pi-hole; trusted and servers may reach IoT).
#
# Run on the router after the VLAN migration. Each section can be undone with the
# command in its "Undo" line.

# --- 1. No backup DNS for IoT -------------------------------------------------
# An outside backup DNS server lets devices skip Pi-hole. Both Pi-holes only.
# Undo: /ip dhcp-server network set [find comment="iot"] dns-server=192.168.30.53,94.140.14.14
/ip dhcp-server network set [find comment="iot"] dns-server=192.168.30.53,192.168.30.54

# --- 2. Hard-coded DNS goes to Pi-hole anyway ---------------------------------
# Many devices ignore DHCP and ask 8.8.8.8 directly. Rewrite any plain DNS
# query from IoT so Pi-hole answers it.
# Undo: /ip firewall nat remove [find comment~"iot: force DNS"]
/ip firewall nat
add chain=dstnat in-interface-list=IOT protocol=udp dst-port=53 dst-address-list=!pihole \
    action=dst-nat to-addresses=192.168.30.53 comment="iot: force DNS to Pi-hole"
add chain=dstnat in-interface-list=IOT protocol=tcp dst-port=53 dst-address-list=!pihole \
    action=dst-nat to-addresses=192.168.30.53 comment="iot: force DNS to Pi-hole"

# --- 3. Block encrypted DNS that would bypass Pi-hole -------------------------
# DNS over TLS (853) from IoT is dropped outright. DNS over HTTPS runs on 443,
# so block 443 only towards well-known public resolvers.
# Undo: /ip firewall filter remove [find comment~"iot: block"]
#       /ip firewall address-list remove [find list=public-dns]
/ip firewall address-list
add list=public-dns address=8.8.8.8
add list=public-dns address=8.8.4.4
add list=public-dns address=1.1.1.1
add list=public-dns address=1.0.0.1
add list=public-dns address=9.9.9.9
add list=public-dns address=149.112.112.112
add list=public-dns address=94.140.14.14
add list=public-dns address=94.140.15.15
add list=public-dns address=208.67.222.222
add list=public-dns address=208.67.220.220
add list=public-dns address=dns.google
add list=public-dns address=cloudflare-dns.com
add list=public-dns address=mozilla.cloudflare-dns.com
add list=public-dns address=dns.quad9.net
add list=public-dns address=doh.opendns.com
add list=public-dns address=dns.adguard-dns.com
add list=public-dns address=dns.nextdns.io

/ip firewall filter
add chain=forward in-interface-list=IOT protocol=tcp dst-port=853 action=drop \
    comment="iot: block DNS over TLS" place-before=[find comment="iot: internet only"]
add chain=forward in-interface-list=IOT protocol=udp dst-port=853 action=drop \
    comment="iot: block DNS over QUIC" place-before=[find comment="iot: internet only"]
add chain=forward in-interface-list=IOT dst-address-list=public-dns action=drop \
    comment="iot: block public resolvers (DoH)" place-before=[find comment="iot: internet only"]

# --- 4. (Optional) stop sharing device names with IoT -------------------------
# The mDNS repeater lets IoT devices see names and services announced on trusted
# (phones, computers), and lets phones find the TV and Echo for casting.
# Removing IoT keeps your devices invisible to it, but AirPlay/casting and
# Spotify Connect discovery from your phone to IoT devices stop working.
# Undo: /ip dns set mdns-repeat-ifaces=vlan10-trusted,vlan20-iot,vlan30-servers
# /ip dns set mdns-repeat-ifaces=vlan10-trusted,vlan30-servers
