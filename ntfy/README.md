# ntfy

Self-hosted push notifications at `https://ntfy.dmitriyr.com`, used by the Ansible
update playbooks. Access is deny-by-default, so set up two logins after the first deploy.
Run these on the Docker host (`docker exec` prompts for passwords; nothing is stored in git):

```bash
# You, for the phone app (can read and write everything)
docker exec -it ntfy ntfy user add --role=admin <your-name>

# Ansible: may only publish to the updates topic
docker exec -it ntfy ntfy user add ansible
docker exec ntfy ntfy access ansible homelab-updates write-only
docker exec ntfy ntfy token add ansible          # prints tk_...
```

Put the `tk_...` token in Semaphore: **Variable Groups → default → Secrets**, extra
variable `notify_token`. Add `notify_url` = `https://ntfy.dmitriyr.com/homelab-updates`
under **Variables**.

In the ntfy iPhone app: Settings → Default server `https://ntfy.dmitriyr.com`, sign in with
your user under Settings → Users, then subscribe to `homelab-updates`.
