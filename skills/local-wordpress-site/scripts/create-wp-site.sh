#!/usr/bin/env bash
set -euo pipefail

# Create a local WordPress site on macOS using Homebrew (Nginx + PHP-FPM + MySQL + mkcert)
# No XAMPP / MAMP / LocalWP / Docker required.

usage() {
  cat <<'EOF'
Usage: create-wp-site.sh <domain> [options]

Options:
  --dir <path>       Project root directory (default: $HOME/PROJECT/<domain>)
  --db <name>        MySQL database name (default: auto from domain, e.g. abc_com_wp)
  --title <title>    WordPress site title (default: <domain>)
  --user <username>  WordPress admin username (default: admin)
  --pass <password>  WordPress admin password (default: admin123)
  --email <email>    WordPress admin email (default: admin@<domain>)
  --no-ssl           Configure HTTP only (skip mkcert SSL)
  --force            Overwrite if project directory already exists
  -h, --help         Show this help
EOF
}

if [[ $# -lt 1 ]]; then
  usage
  exit 1
fi

RAW_DOMAIN=""
PROJECT_DIR=""
DB_NAME=""
SITE_TITLE=""
WP_USER="admin"
WP_PASS="admin123"
WP_EMAIL=""
USE_SSL=1
FORCE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --dir)
      PROJECT_DIR="$2"
      shift 2
      ;;
    --db)
      DB_NAME="$2"
      shift 2
      ;;
    --title)
      SITE_TITLE="$2"
      shift 2
      ;;
    --user)
      WP_USER="$2"
      shift 2
      ;;
    --pass)
      WP_PASS="$2"
      shift 2
      ;;
    --email)
      WP_EMAIL="$2"
      shift 2
      ;;
    --no-ssl)
      USE_SSL=0
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    -*)
      echo "Unknown option: $1" >&2
      usage
      exit 1
      ;;
    *)
      if [[ -z "$RAW_DOMAIN" ]]; then
        RAW_DOMAIN="$1"
      else
        echo "Unexpected argument: $1" >&2
        usage
        exit 1
      fi
      shift
      ;;
  esac
done

# Sanitize domain: lowercase, strip protocol, path, leading www.
DOMAIN="$(printf '%s' "$RAW_DOMAIN" | tr '[:upper:]' '[:lower:]' | sed -E 's#^https?://##; s#/.*$##; s#^www\.##')"

if [[ -z "$DOMAIN" ]] || ! [[ "$DOMAIN" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$ ]]; then
  echo "Error: Invalid domain name: '$RAW_DOMAIN'" >&2
  exit 1
fi

DEFAULT_BASE_DIR="${HOME}/PROJECT"
PROJECT_DIR="${PROJECT_DIR:-${DEFAULT_BASE_DIR}/${DOMAIN}}"
SITE_TITLE="${SITE_TITLE:-${DOMAIN}}"
WP_EMAIL="${WP_EMAIL:-admin@${DOMAIN}}"

if [[ -z "$DB_NAME" ]]; then
  DB_BASE="$(printf '%s' "$DOMAIN" | tr '.-' '_' | sed -E 's/[^a-z0-9_]+//g' | cut -c1-56)"
  DB_NAME="${DB_BASE}_wp"
fi

if ! [[ "$DB_NAME" =~ ^[a-zA-Z0-9_]+$ ]]; then
  echo "Error: Invalid database name: '$DB_NAME'" >&2
  exit 1
fi

SCHEME="https"
if [[ "$USE_SSL" -eq 0 ]]; then
  SCHEME="http"
fi
SITE_URL="${SCHEME}://${DOMAIN}"

BREW_PREFIX="$(brew --prefix)"
NGINX_ETC="${BREW_PREFIX}/etc/nginx"
NGINX_SERVERS="${NGINX_ETC}/servers"
NGINX_SSL="${NGINX_ETC}/ssl"
NGINX_LOG="${BREW_PREFIX}/var/log/nginx"
CURRENT_USER="$(id -un)"

echo "==> Setting up WordPress site: ${SITE_URL}"
echo "    Directory : ${PROJECT_DIR}"
echo "    Database  : ${DB_NAME}"
echo "    Admin     : ${WP_USER} / ${WP_PASS} (${WP_EMAIL})"

# 1. Check / install Homebrew packages
echo "==> [1/6] Checking Homebrew services (php, mysql, nginx, mkcert)..."
for pkg in php mysql nginx; do
  if ! brew list --formula "$pkg" >/dev/null 2>&1; then
    echo "    Installing $pkg via Homebrew..."
    brew install "$pkg"
  fi
done

if [[ "$USE_SSL" -eq 1 ]] && ! brew list --formula mkcert >/dev/null 2>&1; then
  echo "    Installing mkcert via Homebrew..."
  brew install mkcert
fi

# Start MySQL and PHP-FPM if not already running
if ! nc -z -w 1 127.0.0.1 3306 >/dev/null 2>&1; then
  echo "    Starting mysql service..."
  brew services start mysql
  for _ in $(seq 1 15); do
    nc -z -w 1 127.0.0.1 3306 >/dev/null 2>&1 && break
    sleep 1
  done
fi

if ! nc -z -w 1 127.0.0.1 9000 >/dev/null 2>&1; then
  echo "    Starting php (PHP-FPM) service..."
  brew services start php
  for _ in $(seq 1 10); do
    nc -z -w 1 127.0.0.1 9000 >/dev/null 2>&1 && break
    sleep 1
  done
fi

# Ensure nginx.conf runs worker processes as current user so it can read $HOME/PROJECT
if grep -qE '^\s*#?\s*user\s+nobody;' "${NGINX_ETC}/nginx.conf"; then
  sed -i '' -E "s|^\s*#?\s*user\s+nobody;|user  ${CURRENT_USER} staff;|" "${NGINX_ETC}/nginx.conf"
  echo "    Updated nginx.conf worker user -> ${CURRENT_USER} staff"
fi

# 2. Download & extract latest WordPress
echo "==> [2/6] Downloading latest WordPress into ${PROJECT_DIR}..."
if [[ -d "$PROJECT_DIR" ]] && [[ -n "$(ls -A "$PROJECT_DIR" 2>/dev/null || true)" ]]; then
  if [[ "$FORCE" -ne 1 ]]; then
    echo "Error: Directory '${PROJECT_DIR}' already exists and is not empty. Pass --force to overwrite." >&2
    exit 1
  fi
fi

mkdir -p "$PROJECT_DIR"
TMP_TAR="$(mktemp /tmp/wp-latest.XXXXXX.tar.gz)"
trap 'rm -f "$TMP_TAR"' EXIT
curl -fSL https://wordpress.org/latest.tar.gz -o "$TMP_TAR"
tar -xzf "$TMP_TAR" --strip-components=1 -C "$PROJECT_DIR"
rm -f "$TMP_TAR"

WP_VERSION="$(php -r "require '${PROJECT_DIR}/wp-includes/version.php'; echo \$wp_version;")"
echo "    WordPress ${WP_VERSION} extracted."

# 3. Create MySQL database & generate wp-config.php
echo "==> [3/6] Creating MySQL database '${DB_NAME}' and wp-config.php..."
mysql -u root -e "CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"

PROJECT_DIR="$PROJECT_DIR" DB_NAME="$DB_NAME" php -r '
$dir = getenv("PROJECT_DIR");
$db  = getenv("DB_NAME");
$sample = file_get_contents($dir . "/wp-config-sample.php");
$salts  = @file_get_contents("https://api.wordpress.org/secret-key/1.1/salt/");
if (!$salts || strpos($salts, "AUTH_KEY") === false) {
    // Fallback local random salts if offline
    $keys = ["AUTH_KEY","SECURE_AUTH_KEY","LOGGED_IN_KEY","NONCE_KEY","AUTH_SALT","SECURE_AUTH_SALT","LOGGED_IN_SALT","NONCE_SALT"];
    $lines = [];
    foreach ($keys as $k) {
        $lines[] = "define( \x27" . $k . "\x27, \x27" . bin2hex(random_bytes(32)) . "\x27 );";
    }
    $salts = implode("\n", $lines);
}
$config = str_replace(
    ["database_name_here", "username_here", "password_here", "localhost"],
    [$db, "root", "", "127.0.0.1"],
    $sample
);
$config = preg_replace(
    "/define\(\s*\x27AUTH_KEY\x27.*?define\(\s*\x27NONCE_SALT\x27.*?\);/s",
    trim($salts),
    $config
);
$extra = "define( \x27WP_DEBUG\x27, true );\ndefine( \x27WP_DEBUG_LOG\x27, true );\ndefine( \x27WP_DEBUG_DISPLAY\x27, false );\ndefine( \x27FS_METHOD\x27, \x27direct\x27 );\n";
$config = str_replace("define( \x27WP_DEBUG\x27, false );", $extra, $config);
file_put_contents($dir . "/wp-config.php", $config);
'
php -l "${PROJECT_DIR}/wp-config.php" >/dev/null

# 4. Run native WordPress installation
echo "==> [4/6] Installing WordPress tables & admin account..."
PROJECT_DIR="$PROJECT_DIR" DOMAIN="$DOMAIN" SITE_URL="$SITE_URL" SITE_TITLE="$SITE_TITLE" WP_USER="$WP_USER" WP_PASS="$WP_PASS" WP_EMAIL="$WP_EMAIL" USE_SSL="$USE_SSL" php -r '
define("WP_INSTALLING", true);
$_SERVER["HTTP_HOST"]      = getenv("DOMAIN");
$_SERVER["SERVER_NAME"]    = getenv("DOMAIN");
$_SERVER["SERVER_PORT"]    = getenv("USE_SSL") === "1" ? "443" : "80";
$_SERVER["HTTPS"]          = getenv("USE_SSL") === "1" ? "on" : "off";
$_SERVER["REQUEST_URI"]    = "/wp-admin/install.php";
$_SERVER["SCRIPT_NAME"]    = "/wp-admin/install.php";
$_SERVER["PHP_SELF"]       = "/wp-admin/install.php";
$_SERVER["REQUEST_METHOD"] = "POST";

require_once getenv("PROJECT_DIR") . "/wp-load.php";
require_once getenv("PROJECT_DIR") . "/wp-admin/includes/upgrade.php";

$userName = getenv("WP_USER");
$userPass = getenv("WP_PASS");
$userMail = getenv("WP_EMAIL");
$siteUrl  = getenv("SITE_URL");
$title    = getenv("SITE_TITLE");

if (!is_blog_installed()) {
    wp_install($title, $userName, $userMail, true, "", $userPass);
} else {
    $u = get_user_by("login", $userName);
    if ($u) {
        wp_set_password($userPass, $u->ID);
    } else {
        $uid = wp_create_user($userName, $userPass, $userMail);
        (new WP_User($uid))->set_role("administrator");
    }
}
update_option("siteurl", $siteUrl);
update_option("home", $siteUrl);
update_option("permalink_structure", "/%postname%/");
'

# Verify authentication
PROJECT_DIR="$PROJECT_DIR" DOMAIN="$DOMAIN" WP_USER="$WP_USER" WP_PASS="$WP_PASS" USE_SSL="$USE_SSL" php -r '
$_SERVER["HTTP_HOST"] = getenv("DOMAIN");
$_SERVER["HTTPS"]     = getenv("USE_SSL") === "1" ? "on" : "off";
require_once getenv("PROJECT_DIR") . "/wp-load.php";
$u = wp_authenticate(getenv("WP_USER"), getenv("WP_PASS"));
if (is_wp_error($u)) {
    fwrite(STDERR, "Auth verification failed: " . $u->get_error_message() . "\n");
    exit(1);
}
echo "    Admin login verified: " . $u->user_login . " (" . implode(",", $u->roles) . ")\n";
'

# 5. Generate SSL cert & write Nginx vhost
echo "==> [5/6] Configuring Nginx virtual host (and SSL)..."
mkdir -p "$NGINX_SERVERS" "$NGINX_SSL" "$NGINX_LOG"
VHOST_FILE="${NGINX_SERVERS}/${DOMAIN}.conf"

if [[ "$USE_SSL" -eq 1 ]]; then
  CERT_FILE="${NGINX_SSL}/${DOMAIN}.pem"
  KEY_FILE="${NGINX_SSL}/${DOMAIN}-key.pem"
  mkcert -cert-file "$CERT_FILE" -key-file "$KEY_FILE" "$DOMAIN" "www.${DOMAIN}"

  cat > "$VHOST_FILE" <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name ${DOMAIN} www.${DOMAIN};

    return 301 https://\$host\$request_uri;
}

server {
    listen 443 ssl;
    listen [::]:443 ssl;
    http2 on;
    server_name ${DOMAIN} www.${DOMAIN};

    ssl_certificate     ${CERT_FILE};
    ssl_certificate_key ${KEY_FILE};
    ssl_protocols       TLSv1.2 TLSv1.3;
    ssl_ciphers         HIGH:!aNULL:!MD5;

    root ${PROJECT_DIR};
    index index.php index.html index.htm;

    client_max_body_size 128M;

    access_log ${NGINX_LOG}/${DOMAIN}.access.log;
    error_log  ${NGINX_LOG}/${DOMAIN}.error.log;

    location / {
        try_files \$uri \$uri/ /index.php?\$args;
    }

    location ~ \.php\$ {
        try_files \$uri =404;
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        fastcgi_param HTTPS on;
        fastcgi_pass 127.0.0.1:9000;
        fastcgi_index index.php;
    }

    location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg|webp|woff|woff2|ttf)\$ {
        expires max;
        log_not_found off;
    }

    location ~ /\.ht {
        deny all;
    }
}
EOF
else
  cat > "$VHOST_FILE" <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name ${DOMAIN} www.${DOMAIN};

    root ${PROJECT_DIR};
    index index.php index.html index.htm;

    client_max_body_size 128M;

    access_log ${NGINX_LOG}/${DOMAIN}.access.log;
    error_log  ${NGINX_LOG}/${DOMAIN}.error.log;

    location / {
        try_files \$uri \$uri/ /index.php?\$args;
    }

    location ~ \.php\$ {
        try_files \$uri =404;
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        fastcgi_pass 127.0.0.1:9000;
        fastcgi_index index.php;
    }

    location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg|webp|woff|woff2|ttf)\$ {
        expires max;
        log_not_found off;
    }

    location ~ /\.ht {
        deny all;
    }
}
EOF
fi

# 6. Validate Nginx syntax & PHP rendering
echo "==> [6/6] Validating Nginx configuration and WordPress rendering..."
nginx -t

PROJECT_DIR="$PROJECT_DIR" DOMAIN="$DOMAIN" USE_SSL="$USE_SSL" php -r '
$_SERVER["HTTP_HOST"]      = getenv("DOMAIN");
$_SERVER["HTTPS"]          = getenv("USE_SSL") === "1" ? "on" : "off";
$_SERVER["REQUEST_URI"]    = "/";
$_SERVER["REQUEST_METHOD"] = "GET";
ob_start();
require getenv("PROJECT_DIR") . "/index.php";
$html = ob_get_clean();
if (strlen($html) < 500) {
    fwrite(STDERR, "Warning: Rendered HTML unexpectedly short (" . strlen($html) . " bytes)\n");
    exit(1);
}
preg_match("/<title>(.*?)<\/title>/s", $html, $m);
echo "    Homepage rendered OK (" . strlen($html) . " bytes, title: " . trim($m[1] ?? "N/A") . ")\n";
'

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
echo ""
echo "================================================================"
echo "DONE! Local WordPress ${WP_VERSION} is ready for ${SITE_URL}"
echo "  Project   : ${PROJECT_DIR}"
echo "  Database  : ${DB_NAME} (MySQL 127.0.0.1, user: root, pass: empty)"
echo "  Admin URL : ${SITE_URL}/wp-admin"
echo "  Login     : ${WP_USER} / ${WP_PASS}"
echo "  Nginx     : ${VHOST_FILE}"
echo ""
echo "Run this 1 command in Terminal (requires macOS sudo password) to"
echo "trust local SSL CA, map /etc/hosts, and start/reload Nginx:"
echo ""
echo "  sudo \"${SCRIPT_DIR}/activate-domain.sh\" ${DOMAIN}"
echo "================================================================"
