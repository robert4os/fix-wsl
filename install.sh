#!/bin/bash
# install.sh - Install WSL DNS fix with cron and sudoers
#
# Run: ./install.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRON_SCHEDULE="0 * * * *"  # Every hour
LOG_FILE="$SCRIPT_DIR/dns.log"

# Load .env
if [[ -f "$SCRIPT_DIR/.env" ]]; then
    source "$SCRIPT_DIR/.env"
else
    echo "Error: .env file not found. Copy .env.example to .env and set WSL_USER."
    exit 1
fi

if [[ -z "${WSL_USER:-}" ]]; then
    echo "Error: WSL_USER not set in .env"
    exit 1
fi

echo "=== WSL DNS Fix Installer ==="
echo

# 1. Check if running in WSL
if ! grep -qi microsoft /proc/version 2>/dev/null; then
    echo "⚠ Not running in WSL, nothing to install."
    exit 0
fi

# 2. Make script executable
echo "→ Making scripts executable..."
chmod +x "$SCRIPT_DIR/fix-wsl-dns.sh"

# 3. Install sudoers file
echo "→ Installing sudoers config for user '$WSL_USER' (requires sudo)..."
sed "s/__USER__/$WSL_USER/g" "$SCRIPT_DIR/sudoers-wsl-dns" | sudo tee /etc/sudoers.d/wsl-dns > /dev/null
sudo chmod 440 /etc/sudoers.d/wsl-dns
echo "  ✓ Installed /etc/sudoers.d/wsl-dns"

# 4. Setup cron job (avoid duplicates)
echo "→ Setting up cron job..."
CRON_CMD="$SCRIPT_DIR/fix-wsl-dns.sh >> $LOG_FILE 2>&1"
CRON_ENTRY="$CRON_SCHEDULE $CRON_CMD"

# Remove old entries if exist, then add new (hourly + on boot/WSL start)
REBOOT_ENTRY="@reboot sleep 10 && $CRON_CMD"
(crontab -l 2>/dev/null | grep -v "fix-wsl-dns.sh"; echo "$CRON_ENTRY"; echo "$REBOOT_ENTRY") | crontab -
echo "  ✓ Cron job installed: $CRON_SCHEDULE + @reboot"

# 5. Run fix immediately
echo "→ Running DNS fix now..."
"$SCRIPT_DIR/fix-wsl-dns.sh"

echo
echo "=== Installation complete ==="
echo
echo "The script will run automatically every hour and on WSL start."
echo "Logs: $LOG_FILE"
echo
echo "To uninstall:"
echo "  ./uninstall.sh"
