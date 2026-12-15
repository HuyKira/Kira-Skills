---
name: local-wordpress-site
description: >-
  Create and configure a new local WordPress website with a custom domain (e.g. abc.com)
  on macOS using native Homebrew services (Nginx, PHP-FPM, MySQL, and local HTTPS SSL via mkcert),
  without XAMPP, MAMP, LocalWP, or Docker. Use this skill whenever the user asks to create,
  spin up, or install a new local WordPress site/project for any domain (e.g. "tạo website
  wordpress mới với tên miền abc.com", "cài wordpress local", "create a local WordPress site").
---

# Local WordPress Site (Homebrew LEMP + SSL)

Automates creating a complete local WordPress website on macOS using Homebrew **Nginx + PHP-FPM + MySQL + mkcert SSL** — zero XAMPP/MAMP/LocalWP/Docker required.

## Defaults

Unless the user specifies otherwise, use:

- **Project directory**: `~/PROJECT/<domain>`
- **Database**: `<domain_sanitized>_wp` (MySQL `127.0.0.1`, user `root`, empty password, `utf8mb4_unicode_ci`)
- **WordPress version**: Latest from `https://wordpress.org/latest.tar.gz`
- **Admin login**: `admin` / `admin123` (`admin@<domain>`)
- **Protocol**: HTTPS (`https://<domain>`) with local SSL certificate via `mkcert` and automatic HTTP → HTTPS redirect
- **Permalinks**: `/%postname%/`

## Procedure

### 1. Parse user options

Extract the target `<domain>` (strip `http://`, `https://`, `www.`, and trailing slashes). Only override defaults if the user explicitly mentions custom values (`--user`, `--pass`, `--email`, `--title`, `--dir`, `--db`, or `--no-ssl`).

If the target directory `~/PROJECT/<domain>` already exists and is non-empty, **stop and ask the user** before passing `--force` or touching existing files/databases.

### 2. Run the automated setup script

Run [create-wp-site.sh](./scripts/create-wp-site.sh) from this skill's directory (resolve `<skill-dir>` from this `SKILL.md` path):

```bash
"<skill-dir>/scripts/create-wp-site.sh" <domain> \
  [--user <user>] [--pass <pass>] [--title "<title>"] [--dir <path>] [--db <name>] [--no-ssl]
```

What the script performs and verifies automatically:
1. Ensures Homebrew `php`, `mysql`, `nginx`, and `mkcert` are installed, starts `mysql` and `php` (PHP-FPM on `127.0.0.1:9000`), and ensures `nginx.conf` worker `user` matches the local macOS user (prevents HTTP 403 on `~/PROJECT`).
2. Downloads and extracts the latest WordPress into `~/PROJECT/<domain>`.
3. Creates the MySQL database and generates `wp-config.php` with fresh salts, `DB_HOST = 127.0.0.1`, `WP_DEBUG_LOG = true`, and `FS_METHOD = direct`.
4. Runs WordPress native `wp_install()`, sets `siteurl`/`home` and `/%postname%/` permalinks, and verifies `wp_authenticate()` succeeds.
5. Generates a local SSL certificate for `<domain>` and `www.<domain>` in `/opt/homebrew/etc/nginx/ssl/` and writes `/opt/homebrew/etc/nginx/servers/<domain>.conf` listening on both IPv4 and IPv6 (`80` and `443`).
6. Validates `nginx -t` and confirms WordPress renders the homepage cleanly with zero PHP errors.

### 3. Activate domain in `/etc/hosts`, System Keychain, and Nginx

Editing `/etc/hosts`, trusting the `mkcert` Root CA in macOS System Keychain, and binding Nginx to ports `80`/`443` require `sudo`.

Give the user this single command to run in Terminal (enters macOS password once, using the resolved path of this skill):

```bash
sudo "<skill-dir>/scripts/activate-domain.sh" <domain>
```

What [activate-domain.sh](./scripts/activate-domain.sh) does:
- Trusts the local `mkcert` Root CA in `/Library/Keychains/System.keychain` (skipped automatically once already trusted).
- Appends both IPv4 (`127.0.0.1`) and IPv6 (`::1`) entries for `<domain>` and `www.<domain>` to `/etc/hosts` (prevents live `.com` domains with AAAA records from leaking to remote hosts like Hostinger/Cloudflare).
- Flushes macOS DNS cache (`dscacheutil -flushcache` and `killall -HUP mDNSResponder`).
- Runs `nginx -t`, restarts Homebrew Nginx, and verifies `https://<domain>/`.

### 4. Report and verify

Present a concise summary with clickable `file://` links:
- Site URL (`https://<domain>`) & Admin URL (`https://<domain>/wp-admin`)
- Admin credentials (`user` / `pass`)
- Project folder, `wp-config.php`, database name, and Nginx vhost file
- The 1-line `sudo` activation command

Remind the user that if `<domain>` is a real `.com` domain they recently opened in Chrome, they should restart Chrome or click **Clear host cache** at `chrome://net-internals/#dns` after running the command. When the user confirms activation is done, verify live in the browser if requested.
