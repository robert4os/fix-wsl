#!/bin/bash
# install.sh - Install WSL DNS fix with cron and sudoers
#
# Run: ./install.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRON_SCHEDULE="0 */6 * * *"  # Every 6 hours
LOG_FILE="$SCRIPT_DIR/dns.log"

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
echo "→ Installing sudoers config (requires sudo)..."
sudo cp "$SCRIPT_DIR/sudoers-wsl-dns" /etc/sudoers.d/wsl-dns
sudo chmod 440 /etc/sudoers.d/wsl-dns
echo "  ✓ Installed /etc/sudoers.d/wsl-dns"

# 4. Setup cron job (avoid duplicates)
echo "→ Setting up cron job..."
CRON_CMD="$SCRIPT_DIR/fix-wsl-dns.sh >> $LOG_FILE 2>&1"
CRON_ENTRY="$CRON_SCHEDULE $CRON_CMD"

# Remove old entry if exists, then add new
(crontab -l 2>/dev/null | grep -v "fix-wsl-dns.sh"; echo "$CRON_ENTRY") | crontab -
echo "  ✓ Cron job installed: $CRON_SCHEDULE"

# 5. Run fix immediately
echo "→ Running DNS fix now..."
"$SCRIPT_DIR/fix-wsl-dns.sh"

echo
echo "=== Installation complete ==="
echo
echo "The script will run automatically every 6 hours."
echo "Logs: $LOG_FILE"
echo
echo "To uninstall:"
echo "  ./uninstall.sh"
