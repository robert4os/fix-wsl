#!/bin/bash
# fix-wsl-dns.sh - Resolve Microsoft domains via DoH to bypass WSL DNS routing issues
# 
# Problem: WSL cannot reach some Microsoft IPs (6.6.0.7) returned by UDP DNS,
#          but DoH returns different, reachable IPs (20.190.x.x, 40.126.x.x)
#
# Usage:
#   ./fix-wsl-dns.sh          # Update hosts file
#   ./fix-wsl-dns.sh --check  # Just show what would change
#   ./fix-wsl-dns.sh --clean  # Remove all managed entries
#
# Install cron (every hour + on WSL start):
#   (crontab -l 2>/dev/null; echo "0 * * * * ~/dev/fix-wsl/fix-wsl-dns.sh >> ~/dev/fix-wsl/dns.log 2>&1"; echo "@reboot sleep 10 && ~/dev/fix-wsl/fix-wsl-dns.sh >> ~/dev/fix-wsl/dns.log 2>&1") | crontab -

set -euo pipefail

# Domains that commonly resolve to unreachable IPs in WSL
DOMAINS=(
    "login.microsoftonline.com"
    "login.microsoft.com"
    "graph.microsoft.com"
    "graph.windows.net"
    "management.azure.com"
    "www.microsoft.com"
)

# Marker for managed entries
MARKER="# WSL-DNS-FIX"
HOSTS_FILE="/etc/hosts"
DOH_URL="https://dns.google/resolve"

# Colors (disabled in cron/non-interactive)
if [[ -t 1 ]]; then
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    RED='\033[0;31m'
    NC='\033[0m'
else
    GREEN='' YELLOW='' RED='' NC=''
fi

log() { echo -e "[$(date '+%Y-%m-%d %H:%M:%S')] $1"; }
log_ok() { log "${GREEN}✓${NC} $1"; }
log_warn() { log "${YELLOW}!${NC} $1"; }
log_err() { log "${RED}✗${NC} $1"; }

# Check if running in WSL
is_wsl() {
    [[ -f /proc/version ]] && grep -qi microsoft /proc/version
}

# Query DoH for A record
resolve_doh() {
    local domain="$1"
    curl -s "${DOH_URL}?name=${domain}&type=A" 2>/dev/null | \
        python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    for a in d.get('Answer', []):
        if a.get('type') == 1:  # A record
            print(a['data'])
            break
except: pass
" 2>/dev/null
}

# Test if IP:443 is reachable
test_ip() {
    local ip="$1"
    nc -zw2 "$ip" 443 2>/dev/null
}

# Remove all managed entries
clean_hosts() {
    if grep -q "$MARKER" "$HOSTS_FILE" 2>/dev/null; then
        sudo sed -i "/$MARKER/d" "$HOSTS_FILE"
        log_ok "Cleaned managed entries from $HOSTS_FILE"
    else
        log "No managed entries to clean"
    fi
}

# Update hosts file for a domain
update_host() {
    local domain="$1"
    local ip="$2"
    
    # Remove old entry for this domain (if managed by us)
    sudo sed -i "/$domain.*$MARKER/d" "$HOSTS_FILE"
    
    # Add new entry
    echo -e "$ip\t$domain\t$MARKER" | sudo tee -a "$HOSTS_FILE" > /dev/null
}

# Main
main() {
    local check_only=false
    local clean=false
    
    # Parse args
    for arg in "$@"; do
        case "$arg" in
            --check) check_only=true ;;
            --clean) clean=true ;;
            --help|-h)
                echo "Usage: $0 [--check|--clean|--help]"
                exit 0
                ;;
        esac
    done
    
    # Check WSL
    if ! is_wsl; then
        log_warn "Not running in WSL, skipping"
        exit 0
    fi
    
    # Clean mode
    if $clean; then
        clean_hosts
        exit 0
    fi
    
    log "Checking Microsoft domains via DoH..."
    
    local updated=0
    local failed=0
    
    for domain in "${DOMAINS[@]}"; do
        # Get IP via DoH
        ip=$(resolve_doh "$domain")
        
        if [[ -z "$ip" ]]; then
            log_warn "$domain: DoH lookup failed"
            ((failed++))
            continue
        fi
        
        # Test reachability
        if ! test_ip "$ip"; then
            log_warn "$domain: $ip not reachable"
            ((failed++))
            continue
        fi
        
        # Check if update needed
        current=$(getent hosts "$domain" 2>/dev/null | awk '{print $1}' || echo "")
        
        if [[ "$current" == "$ip" ]]; then
            log "$domain: already $ip"
            continue
        fi
        
        if $check_only; then
            log_warn "$domain: would update $current → $ip"
        else
            update_host "$domain" "$ip"
            log_ok "$domain: $ip"
            ((updated++))
        fi
    done
    
    # Summary
    if $check_only; then
        log "Check complete (no changes made)"
    elif [[ $updated -gt 0 ]]; then
        log_ok "Updated $updated domain(s)"
    else
        log "No updates needed"
    fi
    
    [[ $failed -gt 0 ]] && log_warn "$failed domain(s) failed"
    
    return 0
}

main "$@"
