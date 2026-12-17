# Setting Up NGINX Proxy Manager

This is an overview of my setup for setting up local domain names, creating SSL certificates, and connecting to them via Twingate.

This is done on Proxmox with an LXC running Docker, which I interact with using Portainer.

## Navigation

- [Apps](https://github.com/DmitriyRogo/homelab/tree/main/apps) - List of all the apps and services.
- [Home Assistant](https://github.com/DmitriyRogo/homelab/tree/main/homeassistant) - Smart home services and automation.
- [Proxy, DNS Management](https://github.com/DmitriyRogo/homelab/tree/main/proxy) - NGINX Proxy Manager, CloudFlare Domain Manager, PiHole, and more.
- [Twingate](https://github.com/DmitriyRogo/homelab/tree/main/twingate) - Twingate setup for accessing resources from anywhere...

## How a name like `proxmox.dmitriyr.com` reaches a service

1. **DNS:** Pi-hole (`192.168.30.53`) answers `*.dmitriyr.com` with `192.168.30.11`, the Docker LXC running NGINX Proxy Manager. Setup and the Dec 2026 outage notes are in [pihole/README.md](pihole/README.md). Cloudflare holds the same answer for clients that skip Pi-hole.
2. **TLS:** NPM serves one Let's Encrypt wildcard certificate for `*.dmitriyr.com` (issued with the Cloudflare DNS challenge, so nothing has to be exposed to the internet).
3. **Proxy:** NPM forwards each name to the service listed in [hosts.txt](hosts.txt).

| Name | Forwards to |
| --- | --- |
| proxmox.dmitriyr.com | https://192.168.30.10:8006 |
| hass.dmitriyr.com | http://192.168.30.11:8123 |
| portainer.dmitriyr.com | https://192.168.30.11:9443 |
| npm.dmitriyr.com | http://127.0.0.1:81 |
| pihole.dmitriyr.com | http://192.168.30.53:80 |
| pihole2.dmitriyr.com | http://192.168.30.54:80 |
| pialert.dmitriyr.com | http://192.168.30.12:80 |
| semaphore.dmitriyr.com | http://127.0.0.1:3001 |
| grafana.dmitriyr.com | http://127.0.0.1:3002 |
| git.dmitriyr.com | http://127.0.0.1:3003 |

### Recreating the proxy hosts

[sync-npm.sh](sync-npm.sh) creates every host in `hosts.txt` that NPM doesn't have and updates the forward address of ones that changed. It talks to NPM over HTTPS at https://npm.dmitriyr.com (set `NPM_URL` to override). It needs `jq` and prompts for your NPM password:

```
NPM_EMAIL=you@example.com DRY_RUN=1 ./sync-npm.sh   # preview
NPM_EMAIL=you@example.com ./sync-npm.sh
```

### Home Assistant behind the proxy

Home Assistant rejects proxied requests until it trusts the proxy. Add this to `configuration.yaml` and restart it:

```
http:
  use_x_forwarded_for: true
  trusted_proxies:
    - 192.168.30.11
    - 127.0.0.1
    - 172.16.0.0/12
```

## Installing NGINX Proxy Manager

This is done with the [Docker Compose file](https://github.com/DmitriyRogo/homelab/blob/main/proxy/compose.yaml) within this repository. There are changes to some of the external ports to access 80, 443, and the GUI for NGINX Proxy Manager as well as placing the storage within [volumes](https://docs.docker.com/engine/storage/volumes/). Please change these as needed or use the [official compose file](https://github.com/NginxProxyManager/nginx-proxy-manager) as seen below.

### NGINX Proxy Manager Compose (customized)

```
services:
  proxy:
    image: 'jc21/nginx-proxy-manager:latest'
    container_name: nginx-proxy-manager
    restart: unless-stopped
    network_mode: host
    volumes:
      - data:/data
      - letsencrypt:/etc/letsencrypt
    healthcheck:
      test: ["CMD", "/usr/bin/check-health"]
      interval: 10s
      timeout: 3s
volumes:
  proxy-data:
  proxy-letsencrypt:
```

This is setup as a host network to allow localhost and local networking connections without needing to add ports for all the services to the container.

_Below is a basic compose template from NGINX if you don't want to use [mine](https://github.com/DmitriyRogo/homelab/blob/main/proxy/compose.yaml)._

#### Official Compose from NginxProxyManager/nginx-proxy-manager

Checkout the [quick setup](https://github.com/NginxProxyManager/nginx-proxy-manager?tab=readme-ov-file#quick-setup) section in their official repo.

```
services:
  app:
    image: 'docker.io/jc21/nginx-proxy-manager:latest'
    restart: unless-stopped
    ports:
      - '80:80'
      - '81:81'
      - '443:443'
    volumes:
      - ./data:/data
      - ./letsencrypt:/etc/letsencrypt
```
