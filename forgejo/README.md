# Forgejo: shared Obsidian vault

[Forgejo](https://forgejo.org) is a small self-hosted Git server (like a private GitHub) at
**https://git.dmitriyr.com**. Its main job is the **vault** repo: my Obsidian vault, which my
laptop, phone, the Claude agents and anything else can all read and write.

Why Git instead of a shared folder: every change is a commit, so you can see who changed what
(each agent commits under its own name) and undo anything, including an agent's mistake.
It only needs HTTPS, so the agents (VLAN 50, which may only reach the proxy) need no extra
firewall rules.

- Runs in Docker on the Docker host, listening on `127.0.0.1:3003` behind Nginx Proxy Manager.
- Data (repos and the SQLite database) lives in `/opt/forgejo` on the Docker host.
- Sign-up is off and nothing is visible without signing in. Git over SSH is off.

## Setup

1. **Stack.** In Portainer, add a stack `forgejo` from [`compose.yaml`](compose.yaml).
   Optionally set `TZ` = `America/Los_Angeles`.
2. **Proxy.** Run [`proxy/sync-npm.sh`](../proxy/sync-npm.sh) to add `git.dmitriyr.com`.
   DNS already points every `*.dmitriyr.com` name at the proxy.
3. **First run, right away.** Until the install page is finished, whoever opens it first
   becomes admin, so do this step straight after step 2. Open https://git.dmitriyr.com. The install page is filled in already. Scroll
   to **Administrator account settings**, create your own account (this is the admin), and
   click **Install Forgejo**.
4. **Vault repo.** **+ → New repository**, name `vault`, private. Leave it empty. Then
   **Settings → Branches → Add new rule** for `main`:
   - leave **force push disabled** (the default), so no one can rewrite the history;
   - **Protected file patterns:** `.obsidian/**`, so nothing can push Obsidian settings or
     plugins through the vault. That matters because plugins are code your laptop would run,
     and the agents act on their own.
5. **Agents' account.** **Site administration → User accounts → Create user account**,
   username `agent`. Then, as admin, open the `vault` repo → **Settings → Collaborators**,
   add `agent` with **Write** access. Sign in as `agent` once (to set its password), then
   **Settings → Applications → Generate new token** with *repository: Read and write*. Copy it.
6. **Give the agents the token.** In Semaphore, **Variable Groups → default**:
   - Secrets: `vault_token` = the token
   - If your username isn't `dmitriy`, add extra var `vault_repo` = `yourname/vault`.

   Run **Claude agents: setup**. Each agent gets the vault at `~/vault` and a note in its
   `~/.claude/CLAUDE.md` telling Claude to pull before and commit + push after editing.
7. **Monitoring.** Re-run **Monitoring: setup** so Grafana checks git.dmitriyr.com.

## Obsidian on your laptop

Make a token for yourself (step 5, as your own account) and use it as the password.

```bash
git clone https://git.dmitriyr.com/dmitriy/vault.git ~/vault   # username + token
git config --global credential.helper store                     # remember the token
```

If you already have a vault, copy its files into `~/vault`, then
`git add -A && git commit -m "Import vault" && git push`.

Add a `.gitignore` containing `.obsidian/` (each device keeps its own Obsidian settings;
the branch rule above rejects them anyway).

In Obsidian: **Open folder as vault** → `~/vault`, then install the community plugin
**Git** (by Vinzent). In its settings turn on *Auto pull on startup*, *Auto commit-and-sync
interval* = 5 minutes, and *Pull on startup*.

## Obsidian on your phone

The same **Git** plugin works on iOS and Android (it's slower on big vaults). Create an empty
vault, install the plugin, run **Git: Clone an existing remote repo** with
`https://git.dmitriyr.com/dmitriy/vault.git`, username, and your token. The phone needs to
reach git.dmitriyr.com: at home on Wi-Fi, or away through Twingate.

## Other servers and containers

Anything that can reach the proxy can use the vault with a token (one per machine is easiest
to revoke):

```bash
git clone https://agent:<token>@git.dmitriyr.com/dmitriy/vault.git
```

Pull before writing, commit and push after.

## Backups

Everything is in `/opt/forgejo` on the Docker host. Every clone (laptop, phone, agents) is
also a full copy of the vault with its history.
