# README diagram drafts

Three ways to show the whole homelab at the top of the main README. Pick one (or mix), and it
replaces the hardware-only intro. All three are Mermaid, so GitHub draws them and they stay
editable as text.

---

## Option A: Architecture map

*Everything that's running and how it connects, grouped by network zone.*

```mermaid
flowchart TB
    internet((Internet))
    cf["Cloudflare<br/>DNS · wildcard TLS cert"] --- internet
    tg["Twingate<br/>remote access"] --- internet
    internet === router{{"MikroTik router<br/>firewall · DHCP · 5 VLANs"}}

    router --- trusted["🏠 Trusted · VLAN 10<br/>computers & phones<br/><i>reach everything</i>"]
    router --- servers
    router --- iot["💡 IoT · VLAN 20<br/>smart home devices<br/><i>internet only, DNS forced via Pi-hole</i>"]
    router --- guests["🧳 Guests · VLAN 40<br/>guest Wi-Fi<br/><i>internet only</i>"]
    router --- agents["🤖 Agents · VLAN 50<br/>2× Claude Code VMs<br/><i>internet + web apps only</i>"]

    subgraph servers["🖥️ Servers · VLAN 30 — Proxmox + Raspberry Pi"]
        direction TB
        subgraph web["Web apps · https://*.dmitriyr.com"]
            direction LR
            npm["Nginx Proxy Manager"] --> hass["Home Assistant"] & portainer["Portainer"] & grafana["Grafana"]
        end
        subgraph ops["Automation & monitoring"]
            direction LR
            sema["Semaphore + Ansible<br/>scheduled updates"] -- "results" --> prom["Prometheus"]
        end
        subgraph dns["DNS & ad blocking"]
            direction LR
            ph1["Pi-hole primary"] -. "synced" .-> ph2["Pi-hole backup"]
        end
    end
```

**Good for:** someone who wants to see the actual pieces. **Trade-off:** dense on a phone.

---

## Option B: What it achieves

*Leads with the "why". Each goal lists the services that deliver it.*

```mermaid
mindmap
  root((Homelab))
    🔒 Security
      5 VLANs: trusted, IoT, servers, guests, agents
      Firewall rules fence off IoT, guests, agents
      No ports open to the internet
      Twingate zero-trust remote access
    🕵️ Privacy
      Two Pi-holes, synced
      Ad, tracker and telemetry blocklists
      IoT can't bypass Pi-hole or use encrypted DNS
    🌐 Easy access
      One HTTPS name per app on dmitriyr.com
      Nginx Proxy Manager + wildcard cert
    ⚙️ Automation
      Ansible playbooks in this repo
      Semaphore runs them on a schedule
      Weekly OS updates, Pi-hole sync
    📈 Visibility
      Prometheus + Grafana dashboard
      Uptime, DNS health, hosts, update results
    🤖 AI agents
      Always-on Claude Code VMs
      Isolated VLAN, auto-restart, watched in Grafana
    🏡 Smart home
      Home Assistant
      Devices fenced into the IoT VLAN
```

**Good for:** a quick "what is this and why" read. **Trade-off:** doesn't show how pieces connect.

---

## Option C: How it works, step by step

*Three everyday stories that each cross several services.*

```mermaid
sequenceDiagram
    autonumber
    participant You as You (laptop)
    participant PH as Pi-hole
    participant R as Router firewall
    participant NPM as Nginx Proxy Manager
    participant App as App (e.g. Home Assistant)
    You->>PH: where is hass.dmitriyr.com?
    PH-->>You: the proxy (ads & trackers blocked for every other lookup)
    You->>R: HTTPS request
    R->>NPM: trusted VLAN may reach servers
    NPM->>App: forward with a valid TLS cert
    App-->>You: dashboard
```

```mermaid
sequenceDiagram
    autonumber
    participant TV as Smart TV (IoT)
    participant R as Router firewall
    participant PH as Pi-hole
    TV->>PH: phone home to tracking.example?
    PH-->>TV: blocked
    TV->>R: try 8.8.8.8 or encrypted DNS instead
    R-->>TV: redirected to Pi-hole / dropped
    TV->>R: reach a laptop on trusted VLAN?
    R-->>TV: dropped, IoT is internet-only
```

```mermaid
sequenceDiagram
    autonumber
    participant S as Semaphore (Sat 4 AM)
    participant A as Ansible
    participant H as Servers & agents
    participant P as Prometheus
    participant G as Grafana
    S->>A: run "OS updates"
    A->>H: apt upgrade, reboot if needed
    A->>P: write the results as metrics
    P->>G: dashboard shows ✅ or ❌ per host
```

**Good for:** showing that the pieces actually work together. **Trade-off:** three diagrams, longer page.

---

### Suggested layout

Option B as the opening "what this lab does", then Option A as the architecture map, with the
hardware specs moved below. The README's networking section also still lists the old AmpliFi
as the main router, so I'd refresh that at the same time.
