# VLAN segmentation runbook (MikroTik hAP ax², RouterOS 7)

Status: **ready to review, nothing applied.** Which device goes on which VLAN is kept in a local, untracked inventory (`private/`, gitignored), not in this public repo.

## Zones

| VLAN | Name | Subnet | Who | May reach |
| --- | --- | --- | --- | --- |
| 10 | trusted | 192.168.10.0/24 | Personal computers and phones | Everything |
| 20 | iot | 192.168.20.0/24 | TV, smart-home devices, the IoT access point | Internet, Pi-hole DNS |
| 30 | servers | 192.168.30.0/24 | Pi-hole, Proxmox and its guests (NPM, Portainer, Home Assistant, …) | Internet, IoT (Home Assistant) |
| 40 | guests | 192.168.40.0/24 | Guest Wi-Fi and work devices | Internet, Pi-hole DNS |

Reserved addresses sit below each DHCP pool (`.100–.200`). Planned server addresses: Proxmox `192.168.30.10`, the Docker LXC (NPM, Portainer, Home Assistant) `192.168.30.11`, Pi-hole `192.168.30.53`.

## Why the last attempt broke

The VLAN interfaces, DHCP servers and bridge VLAN rows existed, but `vlan-filtering` was never left on. With it on, the port carrying Proxmox and all its guests landed in VLAN 30 while they still had 192.168.200.x addresses, so the homelab and the proxy lost their gateway. Pi-hole also refuses queries from other subnets by default, so clients on the new VLANs had no DNS. And there were no firewall rules between VLANs, so the split wouldn't have isolated anything.

This runbook avoids each of those: Pi-hole is opened to the other subnets first, the firewall goes in before filtering is turned on, clients move before servers, and servers move in one sitting with their new addresses ready.

## Phases

| Phase | File | What changes | Risk |
| --- | --- | --- | --- |
| 0 | — | `/export file=before-vlans` on the router. Pi-hole: *Permit all origins*. Recable so each router port carries one zone. | none |
| 1 | [`vlan/01-prepare.rsc`](vlan/01-prepare.rsc), then your local reservations script | Zones, firewall, guest SSID (disabled), mDNS repeater; per-device reservations and Wi-Fi VLAN rules. | none: filtering is still off |
| 2 | [`vlan/02-enable-filtering.rsc`](vlan/02-enable-filtering.rsc) | 2a (Safe Mode): filtering on, IoT port tagged. 2b: Wi-Fi and the PC onto trusted. | Wi-Fi and IoT clients reconnect; Safe Mode undoes 2a if you lose access |
| 3 | [`vlan/03-move-servers.rsc`](vlan/03-move-servers.rsc) | Proxmox, its guests and Pi-hole → 192.168.30.x; DNS everywhere → 192.168.30.53. | ~15 min homelab/DNS blip |
| 4 | — | Proxy and DNS on the new addresses: NPM, Pi-hole and Cloudflare records, `proxy/hosts.txt`, Home Assistant `trusted_proxies`, Twingate. | — |

## Caveats

- **Per-device Wi-Fi VLANs** (`/interface wifi access-list ... vlan-id=`) keep already-paired devices on the main SSID while placing them in another VLAN. MikroTik forum reports on its reliability on the hAP ax² vary; the fallback is to join that device to the IoT access point or the guest SSID.
- **Devices behind a Wi-Fi extender** reach the router through the extender's address, so per-device rules can't single them out.
- **Network scanners** such as Pi.Alert only see their own subnet after the move.
- **Home Assistant** should have its network address updated after phase 3.
- **Later:** block vendor tracking from the IoT VLAN. Force IoT DNS through Pi-hole with a dst-nat, block DoH/DoT, and add Pi-hole tracking lists.
