#!/usr/bin/env bash
set -euo pipefail

# Activate a local domain on macOS:
#   1. Trust mkcert local Root CA in System Keychain (once)
#   2. Map IPv4 (127.0.0.1) + IPv6 (::1) in /etc/hosts
#   3. Flush macOS DNS cache
#   4. Start / restart Homebrew Nginx on ports 80 & 443

if [[ $# -lt 1 ]]; then
  echo "Usage: sudo $0 <domain>" >&2
  exit 1
fi

RAW_DOMAIN="$1"
DOMAIN="$(printf '%s' "$RAW_DOMAIN" | tr '[:upper:]' '[:lower:]' | sed -E 's#^https?://##; s#/.*$##; s#^www\.##')"

if [[ -z "$DOMAIN" ]] || ! [[ "$DOMAIN" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$ ]]; then
  echo "Error: Invalid domain name: '$RAW_DOMAIN'" >&2
  exit 1
fi

if [[ "${EUID}" -ne 0 ]]; then
  echo "Error: Please run this script with sudo:" >&2
  echo "  sudo \"$0\" ${DOMAIN}" >&2
  exit 1
fi

TARGET_USER="${SUDO_USER:-$(stat -f '%Su' /dev/console)}"
TARGET_HOME="$(dscl . -read "/Users/${TARGET_USER}" NFSHomeDirectory 2>/dev/null | awk '{print $2}')"
TARGET_HOME="${TARGET_HOME:-/Users/${TARGET_USER}}"

BREW_BIN=""
for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [[ -x "$candidate" ]]; then
    BREW_BIN="$candidate"
    break
  fi
done

if [[ -z "$BREW_BIN" ]]; then
  echo "Error: Homebrew not found." >&2
  exit 1
fi

# 1. Trust mkcert local Root CA in System Keychain if present and not yet trusted
CAROOT="${TARGET_HOME}/Library/Application Support/mkcert"
ROOT_CA="${CAROOT}/rootCA.pem"
if [[ -f "$ROOT_CA" ]]; then
  if ! security find-certificate -c "mkcert" /Library/Keychains/System.keychain >/dev/null 2>&1; then
    echo "==> Trusting mkcert local Root CA in macOS System Keychain..."
    security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain "$ROOT_CA"
  else
    echo "==> mkcert local Root CA is already trusted in System Keychain."
  fi
fi

# 2. Add IPv4 + IPv6 entries to /etc/hosts (idempotent, preserves trailing newline)
if grep -qE "(^|[[:space:]])${DOMAIN}([[:space:]]|$)" /etc/hosts; then
  echo "==> /etc/hosts already contains '${DOMAIN}'."
else
  echo "==> Adding '${DOMAIN}' and 'www.${DOMAIN}' (IPv4 + IPv6) to /etc/hosts..."
  # Ensure trailing newline before appending
  if [[ -s /etc/hosts ]] && [[ "$(tail -c 1 /etc/hosts | wc -l | tr -d ' ')" -eq 0 ]]; then
    printf '\n' >> /etc/hosts
  fi
  printf '127.0.0.1 %s www.%s # Local WP\n::1 %s www.%s # Local WP\n' \
    "$DOMAIN" "$DOMAIN" "$DOMAIN" "$DOMAIN" >> /etc/hosts
fi

# 3. Flush macOS DNS cache
echo "==> Flushing macOS DNS cache..."
dscacheutil -flushcache
killall -HUP mDNSResponder || true

# 4. Validate and start/restart Nginx on ports 80 & 443
NGINX_BIN="$("${BREW_BIN}" --prefix)/bin/nginx"
echo "==> Testing and restarting Nginx..."
"${NGINX_BIN}" -t
"${BREW_BIN}" services restart nginx

sleep 1
echo "==> Verifying local response for ${DOMAIN}..."
if nc -z -w 2 127.0.0.1 443 >/dev/null 2>&1; then
  STATUS="$(curl -sI --max-time 5 "https://${DOMAIN}/" | head -n 1 | tr -d '\r')"
  echo "    HTTPS check: ${STATUS:-OK}"
  echo "Ready! Open: https://${DOMAIN} (Admin: https://${DOMAIN}/wp-admin)"
else
  STATUS="$(curl -sI --max-time 5 "http://${DOMAIN}/" | head -n 1 | tr -d '\r')"
  echo "    HTTP check: ${STATUS:-OK}"
  echo "Ready! Open: http://${DOMAIN} (Admin: http://${DOMAIN}/wp-admin)"
fi
