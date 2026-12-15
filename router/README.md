# MikroTik hAP ax² (RouterOS 7)

Gateway and DHCP server for `192.168.200.0/24` at `192.168.200.1`. DNS is delegated to Pi-hole (`192.168.200.180`).

## VLANs

[`vlan-plan.md`](vlan-plan.md) is the runbook for turning segmentation on, with the RouterOS scripts in [`vlan/`](vlan/).

## Things noticed in the Dec 2026 export (not changed)

- The VLANs (10 trusted, 20 IoT, 30 servers, 40 guests) and their DHCP servers exist, but the bridge doesn't have `vlan-filtering=yes`, so the port PVIDs do nothing and every device is on the untagged `192.168.200.0/24`. Turning filtering on would move ether2/ether3 devices to new subnets and break their fixed addresses, so plan that separately.
- `vlan20-iot` and `vlan40-guests` aren't in the `LAN` interface list.
- A port forward pointed at a host that's offline. Phase 1 of the VLAN runbook removes it.
