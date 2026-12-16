# Monitoring

One page at **https://grafana.dmitriyr.com** showing:

- **Updates:** the result and age of the last Ansible update on each host, plus Semaphore's run counts.
- **Services:** whether each `*.dmitriyr.com` site answers through the proxy, and whether both Pi-holes answer DNS.
- **Proxmox:** each VM and container (running or stopped, CPU, memory), plus host CPU, memory, storage and uptime.
- **Hosts:** CPU, memory, disk and uptime of the Docker host and both Pi-holes.

| Piece | What it does | Listens on (Docker host) |
| --- | --- | --- |
| Grafana | the dashboard | 127.0.0.1:3002, behind NPM |
| Prometheus | collects and stores 30 days of metrics | 127.0.0.1:9090 |
| pve-exporter | reads Proxmox through a read-only API token | 127.0.0.1:9221 |
| blackbox | checks the web services and DNS | 127.0.0.1:9115 |
| node-exporter | Docker host stats and the update results | 127.0.0.1:9100 |

The Pi-holes run node-exporter on port 9100, installed by Ansible. Nothing new is
reachable from outside the servers network.

## Setup

1. **Proxmox read-only token.** In Proxmox, open **Datacenter → Permissions**:
   - **Users → Add:** user `prometheus`, realm `Proxmox VE authentication server`.
   - **API Tokens → Add:** user `prometheus@pve`, token ID `monitoring`, untick
     *Privilege Separation*. Copy the secret it shows once.
   - **Permissions → Add → User Permission:** path `/`, user `prometheus@pve`,
     role `PVEAuditor`.
2. **Semaphore metrics.** Make up a long random password
   (`head -c24 /dev/urandom | base64`). Add it to the Semaphore Portainer stack as
   `SEMAPHORE_METRICS_PASSWORD` and update the stack. In Semaphore, add the same value
   under **Variable Groups → default → Secrets** as `semaphore_metrics_password`.
3. **Config files.** In Semaphore, create a template **Monitoring: setup** with playbook
   `ansible/playbooks/monitoring-setup.yml` and no CLI args, then run it. It installs
   node-exporter on the Pi-holes and copies `monitoring/config` to `/opt/monitoring`
   on the Docker host. Run it again whenever those files change.
4. **Stack.** In Portainer, add a stack `monitoring` from `monitoring/compose.yaml` with
   variables `GRAFANA_ADMIN_PASSWORD`, `PVE_TOKEN_VALUE` (the token secret) and
   `TZ` = `America/Los_Angeles`.
5. **Proxy.** Run `proxy/sync-npm.sh` to add `grafana.dmitriyr.com`.

Sign in to Grafana as `admin`. The dashboard is under **Dashboards → Homelab**.

The update panels fill in after the next update run, and the Semaphore counts start
from the day Prometheus is deployed.

The dashboard JSON is generated: edit `monitoring/tools/build-dashboard.py`, rebuild it with
`python3 monitoring/tools/build-dashboard.py monitoring/config/grafana/dashboards/homelab.json`,
then re-run **Monitoring: setup** and restart the Grafana container.
