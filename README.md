# WSL DNS Fix

Workaround for WSL networking issue where some Microsoft IPs (6.6.0.7 range) are unreachable from WSL even with mirrored networking, while Windows can reach them fine.

## Problem

- WSL UDP DNS (8.8.8.8) returns `6.6.0.7` for `login.microsoftonline.com`
- WSL cannot route to `6.0.0.0/8` range (connection times out)
- Windows can reach the same IPs
- DNS-over-HTTPS returns different, reachable IPs (`20.190.x.x`, `40.126.x.x`)

## Solution

Script queries Google DoH for Microsoft domains and updates `/etc/hosts` with working IPs.

## Quick Start

```bash
./install.sh
```

This will:

1. Make scripts executable
2. Install a sudoers rule for passwordless `/etc/hosts` edits
3. Set up a cron job to run every hour and on WSL start
4. Run the DNS fix immediately

All steps are idempotent — safe to run multiple times.

## Uninstall

```bash
./uninstall.sh
```

This removes the cron job, sudoers rule, and managed `/etc/hosts` entries. Also idempotent.

## Usage

```bash
# Update hosts file with working IPs
./fix-wsl-dns.sh

# Check what would change (dry run)
./fix-wsl-dns.sh --check

# Remove all managed entries
./fix-wsl-dns.sh --clean

# View logs
tail -f dns.log
```

## Scripts

| Script | Purpose |
|--------|---------|
| `install.sh` | Sets up cron, sudoers, and runs the fix |
| `uninstall.sh` | Removes cron, sudoers, and `/etc/hosts` entries |
| `fix-wsl-dns.sh` | Core script that resolves domains via DoH and updates `/etc/hosts` |
| `sudoers-wsl-dns` | Sudoers rule allowing passwordless `tee` and `sed` on `/etc/hosts` |

## Managed Domains

- `login.microsoftonline.com` - Azure AD / Entra ID auth
- `login.microsoft.com` - Microsoft login
- `graph.microsoft.com` - Microsoft Graph API
- `graph.windows.net` - Azure AD Graph (legacy)
- `management.azure.com` - Azure Resource Manager
- `www.microsoft.com` - Microsoft website

## How It Works

1. Queries Google DNS-over-HTTPS (`https://dns.google/resolve`)
2. Gets A record IP for each domain
3. Tests if IP is reachable (TCP 443)
4. Updates `/etc/hosts` with marker comment `# WSL-DNS-FIX`

## Adding More Domains

Edit `DOMAINS` array in `fix-wsl-dns.sh`:

```bash
DOMAINS=(
    "login.microsoftonline.com"
    "your.new.domain.com"
    # ...
)
```

## Troubleshooting

**Script fails silently in cron:**
- Check `~/dev/fix-wsl/dns.log`
- Ensure sudoers file is installed for passwordless operation

**Domain still unreachable:**
- Run `./fix-wsl-dns.sh --check` to see current state
- Try `getent hosts login.microsoftonline.com` to verify hosts file
- Check if DoH is returning IPs: `curl -s "https://dns.google/resolve?name=login.microsoftonline.com&type=A"`

**Remove all changes:**
```bash
./uninstall.sh
```

## Root Cause

Unknown WSL2 networking limitation with `6.0.0.0/8` IP range. Even with `networkingMode=mirrored` and `firewall=false`, WSL cannot reach these IPs while Windows can. Likely a Hyper-V virtual switch issue.

Microsoft recently acquired the `6.0.0.0/8` range (formerly DoD) and is using it for Entra ID services.
