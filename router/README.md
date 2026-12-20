# MikroTik hAP ax² (RouterOS 7)

Gateway, firewall and DHCP server for every VLAN. DNS is handed out as the two Pi-holes (`192.168.30.53`, `192.168.30.54`).

| VLAN | Zone | Subnet | Can reach |
| --- | --- | --- | --- |
| 10 | trusted | 192.168.10.0/24 | everything |
| 20 | iot | 192.168.20.0/24 | internet and Pi-hole only |
| 30 | servers | 192.168.30.0/24 | internet, IoT (Home Assistant) |
| 40 | guests | 192.168.40.0/24 | internet and Pi-hole only |
| 50 | agents | 192.168.50.0/24 | internet, Pi-hole, web services through the proxy, and SSH (port 22) to trusted devices ([`agents-vlan.rsc`](agents-vlan.rsc)) |

- [`vlan-plan.md`](vlan-plan.md) is the runbook that moved the flat `192.168.200.0/24` network onto these VLANs, with the RouterOS scripts in [`vlan/`](vlan/).
- [`iot-privacy.rsc`](iot-privacy.rsc) forces all IoT DNS through Pi-hole and blocks encrypted DNS that would bypass it.

## Network diagram

```mermaid
flowchart TB
    internet((Internet))
    router["MikroTik router<br/>firewall · DHCP · inter-VLAN routing"]
    internet --- router

    subgraph trusted["VLAN 10 · trusted · 192.168.10.0/24"]
        pcs["Computers and phones<br/>(main Wi-Fi + wired)"]
    end

    subgraph servers["VLAN 30 · servers · 192.168.30.0/24"]
        pve["Proxmox .10"]
        docker["Docker host .11<br/>Nginx Proxy Manager · Portainer · Home Assistant · nebula-sync"]
        others["Other VMs .12–.14"]
        ph1["Pi-hole (Raspberry Pi) .53"]
        ph2["Pi-hole backup (LXC) .54"]
        ph1 -. "synced every 30 min" .-> ph2
    end

    subgraph iot["VLAN 20 · IoT · 192.168.20.0/24"]
        ap["IoT access point + wired IoT"]
        smart["Smart home devices"]
    end

    subgraph guests["VLAN 40 · guests · 192.168.40.0/24"]
        guest["Guest Wi-Fi and untrusted laptops"]
    end

    router --- trusted
    router --- servers
    router --- iot
    router --- guests

    trusted == "allowed to everything" ==> servers
    trusted == "control / AirPlay" ==> iot
    servers == "Home Assistant" ==> iot
    iot -- "DNS only (forced, trackers blocked)" --> ph1
    guests -- "DNS only" --> ph1
    iot -. "internet only" .-> internet
    guests -. "internet only" .-> internet
```

IoT and guest devices can't start a connection to any other VLAN; they can only answer one.
Every `*.dmitriyr.com` name resolves (via Pi-hole) to Nginx Proxy Manager on the Docker host.
