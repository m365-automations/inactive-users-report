# Inactive users report — one read-only PowerShell script

Find the users in Microsoft 365 who haven't signed in for a while and export them to CSV. One script, one report: who hasn't signed in for 90 days (or whatever threshold you pick), who has **never** signed in, and how many days it's been — the stale accounts, ex-employees who were never disabled, and licences you're paying for but nobody uses.

**It changes nothing.** The only Microsoft 365 command is `Get-MgUser` — a read. No `Set-`, `New-`, `Update-`, `Remove-`, or `Disable-` commands anywhere. No secrets, no remote code. The only thing it creates is a CSV on your own computer.

## What it reports

Users with no sign-in for at least the threshold (default 90 days), sorted most-inactive first. It uses the last *successful* sign-in as the honest signal — the plain last-sign-in stamp also counts failed attempts, which can make an abandoned account look active. When the successful stamp is empty it falls back to the interactive / non-interactive stamps.

## Requirements

- PowerShell 7 (Windows 10/11 or Windows Server). Windows PowerShell 5.1 will not run it — the `#Requires -Version 7.0` line stops it with a clear error.
- A Microsoft 365 admin account (User Administrator or Global Administrator).
- Sign-in activity needs the `AuditLog.Read.All` scope **and an Entra ID P1 or P2 licence on the tenant**. If every row shows "Never", check the scope and the licence first. Data can lag by up to 24 hours.

## Quick start

```powershell
# 1. Install the Graph module (once)
Install-Module Microsoft.Graph -Scope CurrentUser -Force

# 2. Connect with two read scopes
Connect-MgGraph -Scopes "User.Read.All", "AuditLog.Read.All"

# 3. Run it (90 days is the default)
.\03-inactive-users-report.ps1

# Or pick your own threshold and output file
.\03-inactive-users-report.ps1 -InactiveDays 180 -OutputPath .\stale-180.csv
```

Output: `inactive-users-<date>.csv` in the current folder.

## Before you disable anything

Review the list first. Service accounts and accounts synced from on-premises AD can look inactive even when they're in use. This script finds candidates — it never disables anyone.

## Part of a bigger toolkit

This is one of 10 scripts in the [PowerShell Admin Toolkit](https://yossimeisner.gumroad.com/l/itvjk) — user onboarding and offboarding, licence audits, group and mailbox reports, password expiry, Teams exports, bulk updates, and more. The toolkit is $79 on Gumroad; this script is free here under the MIT licence.
