# Pi-hole DNS for dmitriyr.com

Pi-hole (v6) runs on the Raspberry Pi at `192.168.30.53` (servers VLAN) and is the DNS server every DHCP network hands out.

## Why FQDNs stopped working (Dec 2026)

1. **Cloudflare points at a dead IP.** `dmitriyr.com` has an A record of `192.168.200.221` and `*.dmitriyr.com` is a CNAME to it. Nginx Proxy Manager now lives on `192.168.30.11`; nothing answers on `.221`.
2. **Pi-hole drops the answer anyway.** Pi-hole's DNS-rebind protection strips public answers that point at private IPs, so LAN clients got the CNAME with no address at all.
3. **Conditional forwarding hangs.** `true,192.168.200.0/24,192.168.200.1,lan` sends every `*.lan` and reverse lookup to the MikroTik, which doesn't accept remote DNS requests (and forwards back to Pi-hole if it did). Those queries time out.

## Settings to apply

In the Pi-hole web UI:

1. **Settings → All settings → Miscellaneous → `misc.dnsmasq_lines`**, add:

   ```
   address=/dmitriyr.com/192.168.30.11
   ```

   This answers `dmitriyr.com` and every subdomain with the proxy's address, locally, without asking Cloudflare.
   The same line is in [`dnsmasq-dmitriyr.conf`](dnsmasq-dmitriyr.conf) if you prefer dropping it into `/etc/dnsmasq.d/` (then set `misc.etc_dnsmasq_d = true`).

2. **Settings → DNS → Conditional forwarding**: clear the `true,192.168.200.0/24,192.168.200.1,lan` line. The MikroTik doesn't publish DHCP hostnames in DNS, so there's nothing for it to forward to.

3. **Settings → Local DNS Records**: remove records pointing at hosts that have moved.

4. Check from any LAN machine:

   ```bash
   dig +short proxmox.dmitriyr.com @192.168.30.53   # expect 192.168.30.11
   ```

## Cloudflare (for clients not using Pi-hole)

Change the `dmitriyr.com` A record from `192.168.200.221` to `192.168.30.11` (DNS only, not proxied). The router hands out `8.8.8.8` as the secondary DNS, and Google does return private IPs, so this keeps names working when Pi-hole is down.
