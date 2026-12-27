# dezh — PasarGuard subscription design

Custom subscription page design for PasarGuard: 10 designs, 4 languages
(Persian, English, Russian, Turkish), QR download, app list with real icons.

## Install (one line, on your PasarGuard server as root)

```bash
bash <(curl -Ls https://raw.githubusercontent.com/MaxWorld9050/dezh-design/main/install.sh)
```

The installer downloads `index.html` to
`/var/lib/pasarguard/templates/subscription/`, adds the template settings to
`/opt/pasarguard/.env`, and restarts PasarGuard.

## Manual install

1. Copy `index.html` to `/var/lib/pasarguard/templates/subscription/index.html`
2. Add to `/opt/pasarguard/.env`:
   ```
   CUSTOM_TEMPLATES_DIRECTORY="/var/lib/pasarguard/templates/"
   SUBSCRIPTION_PAGE_TEMPLATE="subscription/index.html"
   ```
3. Restart: `cd /opt/pasarguard && docker compose restart`
