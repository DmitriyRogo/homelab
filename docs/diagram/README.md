# Homelab diagram

`homelab.png` (shown at the top of the main README) is rendered from `homelab.html`.
Edit the HTML, then re-render from this folder:

```bash
chromium --headless=new --hide-scrollbars --window-size=1400,1400 --force-device-scale-factor=2 \
  --virtual-time-budget=15000 --screenshot=homelab.png "file://$PWD/homelab.html"
```

Crop the empty space at the bottom afterwards. App icons come from
[homarr-labs/dashboard-icons](https://github.com/homarr-labs/dashboard-icons).
