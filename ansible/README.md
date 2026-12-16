# Ansible updates (run from Semaphore)

| Playbook | What it does |
| --- | --- |
| [`pihole-update.yml`](playbooks/pihole-update.yml) | OS upgrade + `pihole -up` on one Pi-hole, reboot if needed, then checks FTL is running and DNS resolves and blocks. The primary run refuses to start unless the backup Pi-hole is healthy. |
| [`server-update.yml`](playbooks/server-update.yml) | OS upgrade on the Docker host (where Semaphore runs). If a reboot is needed it is scheduled 5 minutes after the run ends, so the run finishes cleanly. Add more machines to the `servers` group in the inventory as needed. |

Hosts are in [`inventory.yml`](inventory.yml). Both playbooks take `target` (an inventory group). Results show up on the Grafana dashboard.

## Schedule

| Semaphore template | Extra vars | Cron |
| --- | --- | --- |
| Pi-hole: backup | `target: pihole_backup` | `0 3 * * 0` (Sun 3 AM) |
| Pi-hole: primary | `target: pihole_primary` | `0 3 * * 3` (Wed 3 AM) |
| Servers: OS updates | `target: servers:agents` | `0 4 * * 6` (Sat 4 AM) |
| Monitoring: setup | playbook `monitoring-setup.yml`, no target | none, run by hand |
| Claude agents: setup | playbook `claude-agent.yml`, no target | none, run by hand (see [`agents/`](../agents/README.md)) |

The backup goes first so a bad update only ever hits the Pi-hole that isn't the main one.

Every update run records its result on the Docker host, and the Grafana dashboard shows it
(see [`monitoring/`](../monitoring/README.md)).

## 1. Run Semaphore

Deploy [`semaphore/compose.yaml`](semaphore/compose.yaml) as a Portainer stack with the three environment variables it lists. Semaphore only listens on the Docker host itself; open it at `https://semaphore.dmitriyr.com` after running [`proxy/sync-npm.sh`](../proxy/sync-npm.sh) (the entry is already in [`proxy/hosts.txt`](../proxy/hosts.txt)). Bump the pinned image tag in the compose file to update Semaphore.

## 2. Give Ansible a login on each host

Ansible connects as a dedicated `ansible` user with an SSH key and passwordless sudo.

1. In Semaphore: **Key Store → New Key → SSH Key**, name it `ansible`, and generate or paste a private key. Keep the matching public key.
2. On each host (both Pi-holes and every server), as root:
   ```
   apt-get install -y sudo
   useradd -m -s /bin/bash ansible
   install -d -m 700 -o ansible -g ansible /home/ansible/.ssh
   echo 'PASTE-PUBLIC-KEY-HERE' > /home/ansible/.ssh/authorized_keys
   chown ansible:ansible /home/ansible/.ssh/authorized_keys && chmod 600 /home/ansible/.ssh/authorized_keys
   echo 'ansible ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/ansible && chmod 440 /etc/sudoers.d/ansible
   ```

## 3. Set up the project in Semaphore

1. **Repositories → New**: `https://github.com/DmitriyRogo/homelab.git`, branch `main`, no credentials (public repo).
2. **Inventory → New**: type *File*, path `ansible/inventory.yml`, SSH key `ansible`.
3. **Variable Groups (Environment) → New**: `{}`.
4. **Task Templates → New**, one per row of the schedule table: playbook `ansible/playbooks/pihole-update.yml` (or `server-update.yml`), the inventory, repository and environment above, the extra vars from the table, and the cron schedule.

Run **Pi-hole: backup** once by hand first to see it work end to end.
