#Requires -Version 7.0
#Requires -Modules Microsoft.Graph
<#
.SYNOPSIS
    Lists users who have not signed in for a given number of days.

.DESCRIPTION
    Read-only report. Exports a CSV of users whose last sign-in (interactive or
    non-interactive) is older than the threshold, or who have never signed in.
    Useful for finding stale accounts, ex-employees who were never disabled,
    and licences you are paying for but nobody uses.

    Required Graph scopes: User.Read.All, AuditLog.Read.All.

.PARAMETER InactiveDays
    Users with no sign-in for at least this many days are listed. Default: 90.

.PARAMETER OutputPath
    Path for the CSV report. Defaults to inactive-users-<date>.csv in the current folder.

.EXAMPLE
    .\03-inactive-users-report.ps1
    Lists users with no sign-in in the last 90 days.

.EXAMPLE
    .\03-inactive-users-report.ps1 -InactiveDays 180 -OutputPath .\stale-180.csv
    Lists users with no sign-in in the last 180 days.

.NOTES
    Sign-in activity needs the AuditLog.Read.All scope and an Entra ID P1 or P2
    licence on the tenant. If every row shows "Never", check the scope first.
    Data can lag by up to 24 hours. Service accounts and accounts synced from
    on-premises AD can show as inactive even when they are in use - check before
    disabling anything. This script changes nothing; it only reports.
#>
[CmdletBinding()]
param(
    [int]$InactiveDays = 90,

    [string]$OutputPath = ".\inactive-users-$(Get-Date -Format 'yyyyMMdd').csv"
)

if (-not (Get-MgContext)) {
    throw 'Not connected to Microsoft Graph. Run Connect-MgGraph first (see README.md).'
}

$cutoff = (Get-Date).AddDays(-$InactiveDays)

$users = Get-MgUser -All -Property Id, DisplayName, UserPrincipalName, AccountEnabled, CreatedDateTime, SignInActivity

$inactive = foreach ($user in $users) {
    # LastSuccessfulSignInDateTime is the honest "last genuinely accessed" signal:
    # LastSignInDateTime also counts failed attempts, which can make an abandoned
    # account look active. Fall back to the interactive/non-interactive stamps
    # when the successful one is empty (e.g. last success predates Dec 2023).
    $lastSuccessful = $user.SignInActivity.LastSuccessfulSignInDateTime
    $lastInteractive = $user.SignInActivity.LastSignInDateTime
    $lastNonInteractive = $user.SignInActivity.LastNonInteractiveSignInDateTime

    $lastSignIn = $lastSuccessful
    if (-not $lastSignIn) {
        if ($lastInteractive -and $lastNonInteractive) {
            $lastSignIn = if ($lastInteractive -gt $lastNonInteractive) { $lastInteractive } else { $lastNonInteractive }
        }
        elseif ($lastInteractive) { $lastSignIn = $lastInteractive }
        elseif ($lastNonInteractive) { $lastSignIn = $lastNonInteractive }
    }

    $daysInactive = if ($lastSignIn) { [math]::Floor(((Get-Date) - $lastSignIn).TotalDays) } else { $null }

    if (-not $lastSignIn -or $lastSignIn -lt $cutoff) {
        [pscustomobject]@{
            DisplayName       = $user.DisplayName
            UserPrincipalName = $user.UserPrincipalName
            AccountEnabled    = $user.AccountEnabled
            LastSignIn        = if ($lastSignIn) { $lastSignIn } else { 'Never' }
            DaysInactive      = if ($null -ne $daysInactive) { $daysInactive } else { 'Never signed in' }
            CreatedDateTime   = $user.CreatedDateTime
            SortDays          = if ($null -ne $daysInactive) { $daysInactive } else { [int]::MaxValue }
        }
    }
}

$inactive | Sort-Object SortDays -Descending | Select-Object * -ExcludeProperty SortDays |
    Export-Csv -Path $OutputPath -NoTypeInformation -Encoding UTF8

Write-Host "Found $($inactive.Count) users with no sign-in in $InactiveDays days. Report: $OutputPath" -ForegroundColor Cyan
Write-Host 'Review the list before disabling anything - service accounts can look inactive.' -ForegroundColor Yellow
