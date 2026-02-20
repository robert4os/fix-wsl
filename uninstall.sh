#!/bin/bash
# uninstall.sh - Remove WSL DNS fix cron and sudoers
#
# Run: ./uninstall.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== WSL DNS Fix Uninstaller ==="
echo

# 1. Remove cron job
echo "→ Removing cron job..."
crontab -l 2>/dev/null | grep -v "fix-wsl-dns.sh" | crontab - 2>/dev/null || true
echo "  ✓ Cron job removed"

# 2. Remove sudoers file
echo "→ Removing sudoers config..."
if [[ -f /etc/sudoers.d/wsl-dns ]]; then
    sudo rm /etc/sudoers.d/wsl-dns
    echo "  ✓ Removed /etc/sudoers.d/wsl-dns"
else
    echo "  - Not found, skipping"
fi

# 3. Clean hosts file
echo "→ Cleaning /etc/hosts entries..."
"$SCRIPT_DIR/fix-wsl-dns.sh" --clean 2>/dev/null || true

echo
echo "=== Uninstall complete ==="
echo
echo "Note: Log file kept at $SCRIPT_DIR/dns.log"
echo "To remove completely: rm -rf $SCRIPT_DIR"
