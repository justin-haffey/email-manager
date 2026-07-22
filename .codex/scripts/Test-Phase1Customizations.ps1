[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$failures = [System.Collections.Generic.List[string]]::new()
$passes = 0

function Assert-Check {
    param(
        [Parameter(Mandatory)][bool]$Condition,
        [Parameter(Mandatory)][string]$Name
    )

    if ($Condition) {
        $script:passes++
        Write-Output "PASS $Name"
    }
    else {
        $script:failures.Add($Name)
        Write-Output "FAIL $Name"
    }
}

$skills = @(
    'gmail-read-only-intake',
    'calendar-read-only-intake',
    'local-correlated-state',
    'markdown-daily-brief'
)

foreach ($skill in $skills) {
    $skillRoot = Join-Path $repositoryRoot ".codex\skills\email-manager\$skill"
    $skillFile = Join-Path $skillRoot 'SKILL.md'
    $metadataFile = Join-Path $skillRoot 'agents\openai.yaml'
    Assert-Check (Test-Path -LiteralPath $skillFile -PathType Leaf) "$skill SKILL.md exists"
    Assert-Check (Test-Path -LiteralPath $metadataFile -PathType Leaf) "$skill metadata exists"
    if (Test-Path -LiteralPath $skillFile -PathType Leaf) {
        $skillText = Get-Content -Raw -LiteralPath $skillFile
        Assert-Check ($skillText -match "(?ms)^---\s*\r?\nname:\s*$([regex]::Escape($skill))\s*\r?\ndescription:.+?\r?\n---") "$skill frontmatter"
        Assert-Check ($skillText -notmatch '\[TODO:|TODO\b') "$skill has no TODO"
    }
}

$agents = @(
    'email-calendar-supervisor',
    'recruiter-triage-agent',
    'client-ops-monitor-agent',
    'calendar-coordinator-agent',
    'daily-briefing-agent'
)

foreach ($agent in $agents) {
    $agentFile = Join-Path $repositoryRoot ".codex\agents\email-manager\$agent.toml"
    Assert-Check (Test-Path -LiteralPath $agentFile -PathType Leaf) "$agent TOML exists"
    if (Test-Path -LiteralPath $agentFile -PathType Leaf) {
        $agentText = Get-Content -Raw -LiteralPath $agentFile
        Assert-Check ($agentText -match "(?m)^name\s*=\s*`"$([regex]::Escape($agent))`"\s*$") "$agent name matches filename"
        Assert-Check ($agentText -match '(?m)^description\s*=\s*".+"\s*$') "$agent description exists"
        Assert-Check ($agentText -match '(?s)developer_instructions\s*=\s*""".+"""') "$agent instructions exist"
        Assert-Check ($agentText -notmatch '\[TODO:|TODO\b') "$agent has no TODO"
        Assert-Check ($agentText -match '(?m)^\[apps\._default\]\r?\nenabled\s*=\s*false\s*$') "$agent disables inherited apps"
        Assert-Check ($agentText -notmatch '(?m)^\[mcp_servers\.') "$agent defines no inherited MCP server"

        if ($agent -in @('email-calendar-supervisor','recruiter-triage-agent','client-ops-monitor-agent')) {
            $gmailApp = [regex]::Match($agentText, '(?ms)^\[apps\.gmail\]\r?\n(?<body>.*?)(?=^\[|\z)')
            Assert-Check $gmailApp.Success "$agent configures Gmail app"
            Assert-Check ($gmailApp.Groups['body'].Value -match '(?m)^destructive_enabled\s*=\s*false\s*$') "$agent disables Gmail destructive tools"
            Assert-Check ($gmailApp.Groups['body'].Value -match '(?m)^open_world_enabled\s*=\s*false\s*$') "$agent disables Gmail open-world tools"
            Assert-Check ($gmailApp.Groups['body'].Value -match '(?m)^default_tools_enabled\s*=\s*false\s*$') "$agent uses Gmail fail-closed allowlist"
            $gmailTools = @([regex]::Matches($agentText, '(?m)^\[apps\.gmail\.tools\."(?<name>[^"]+)"\]\s*$') | ForEach-Object { $_.Groups['name'].Value } | Sort-Object)
            $expectedGmailTools = @('batch_read_email','batch_read_email_threads','get_profile','list_labels','read_email_thread','search_email_ids','search_emails')
            Assert-Check (-not (Compare-Object $expectedGmailTools $gmailTools)) "$agent exact Gmail tool set"
        }
        if ($agent -in @('email-calendar-supervisor','calendar-coordinator-agent')) {
            $calendarApp = [regex]::Match($agentText, '(?ms)^\[apps\.google_calendar\]\r?\n(?<body>.*?)(?=^\[|\z)')
            Assert-Check $calendarApp.Success "$agent configures Calendar app"
            Assert-Check ($calendarApp.Groups['body'].Value -match '(?m)^destructive_enabled\s*=\s*false\s*$') "$agent disables Calendar destructive tools"
            Assert-Check ($calendarApp.Groups['body'].Value -match '(?m)^open_world_enabled\s*=\s*false\s*$') "$agent disables Calendar open-world tools"
            Assert-Check ($calendarApp.Groups['body'].Value -match '(?m)^default_tools_enabled\s*=\s*false\s*$') "$agent uses Calendar fail-closed allowlist"
            $calendarTools = @([regex]::Matches($agentText, '(?m)^\[apps\.google_calendar\.tools\."(?<name>[^"]+)"\]\s*$') | ForEach-Object { $_.Groups['name'].Value } | Sort-Object)
            $expectedCalendarTools = @('batch_read_event','fetch','get_profile','read_event','search_events')
            Assert-Check (-not (Compare-Object $expectedCalendarTools $calendarTools)) "$agent exact Calendar tool set"
        }

        foreach ($match in [regex]::Matches($agentText, '(?m)^path\s*=\s*"(?<path>\.codex/skills/email-manager/[^\"]+/SKILL\.md)"\s*$')) {
            $boundSkill = Join-Path $repositoryRoot ($match.Groups['path'].Value -replace '/', '\')
            Assert-Check (Test-Path -LiteralPath $boundSkill -PathType Leaf) "$agent skill binding $($match.Groups['path'].Value)"
        }
    }
}

$configPath = Join-Path $repositoryRoot '.codex\config.toml'
$configText = Get-Content -Raw -LiteralPath $configPath
foreach ($registryKey in @('email_calendar_supervisor','recruiter_triage_agent','client_ops_monitor_agent','calendar_coordinator_agent','daily_briefing_agent')) {
    Assert-Check ($configText -match "(?m)^\[agents\.$([regex]::Escape($registryKey))\]\s*$") "registry entry $registryKey"
}

$runnerPath = Join-Path $repositoryRoot '.codex\scripts\Invoke-Phase1ReadOnlyBrief.ps1'
Assert-Check (Test-Path -LiteralPath $runnerPath -PathType Leaf) 'manual runner exists'
if (Test-Path -LiteralPath $runnerPath -PathType Leaf) {
    $runnerText = Get-Content -Raw -LiteralPath $runnerPath
    [void][scriptblock]::Create($runnerText)
    Assert-Check $true 'manual runner parses'
    Assert-Check ($runnerText -match '--cd\s+\$resolvedStateRoot') 'manual runner scopes workspace to state root'
    Assert-Check ($runnerText -match '--ephemeral') 'manual runner is ephemeral'
    Assert-Check ($runnerText -match '--skip-git-repo-check') 'manual runner handles customization-only workspace'
    Assert-Check ($runnerText -match "if \(\[string\]::IsNullOrWhiteSpace\(\`$RepositoryRoot\)\)" -and $runnerText -match "Join-Path \`$PSScriptRoot '\.\.\\\.\.'") 'manual runner resolves default repository root in script body'
    Assert-Check ($runnerText -match '-a\s+untrusted') 'manual runner keeps approvals enabled'
    Assert-Check ($runnerText -match "apps\._default\.enabled=false") 'manual runner disables unlisted root apps'
    foreach ($app in @('gmail','google_calendar')) {
        Assert-Check ($runnerText -match "apps\.$app\.enabled=true") "manual runner enables $app read app"
        Assert-Check ($runnerText -match "apps\.$app\.destructive_enabled=false" -and $runnerText -match "apps\.$app\.open_world_enabled=false" -and $runnerText -match "apps\.$app\.default_tools_enabled=false") "manual runner locks down $app app"
    }
    $runnerGmailTools = @([regex]::Matches($runnerText, 'apps\.gmail\.tools\."(?<name>[^"]+)"\.enabled=true') | ForEach-Object { $_.Groups['name'].Value } | Sort-Object)
    Assert-Check (-not (Compare-Object @('batch_read_email','batch_read_email_threads','get_profile','list_labels','read_email_thread','search_email_ids','search_emails') $runnerGmailTools)) 'manual runner exact Gmail tool set'
    $runnerCalendarTools = @([regex]::Matches($runnerText, 'apps\.google_calendar\.tools\."(?<name>[^"]+)"\.enabled=true') | ForEach-Object { $_.Groups['name'].Value } | Sort-Object)
    Assert-Check (-not (Compare-Object @('batch_read_event','fetch','get_profile','read_event','search_events') $runnerCalendarTools)) 'manual runner exact Calendar tool set'
    Assert-Check ($runnerText -match "mcp_servers=\{\}") 'manual runner clears root MCP servers'
    Assert-Check ($runnerText -match '\[ValidateCount\(1,\s*10\)\]') 'manual runner caps Calendar IDs'
    Assert-Check ($runnerText -match '\[ValidateRange\(1,\s*168\)\]') 'manual runner caps lookback/lookahead'

    $blankAccountRejected = $false
    try {
        & $runnerPath -GmailAccount ' ' -CalendarIds 'calendar-1' -RunClock '2026-07-21T12:00:00-04:00' -ConfirmReadOnly
    }
    catch {
        $blankAccountRejected = $true
    }
    Assert-Check $blankAccountRejected 'manual runner rejects blank Gmail account'

    $blankCalendarRejected = $false
    try {
        & $runnerPath -GmailAccount 'account@example.test' -CalendarIds @('calendar-1',' ') -RunClock '2026-07-21T12:00:00-04:00' -ConfirmReadOnly
    }
    catch {
        $blankCalendarRejected = $true
    }
    Assert-Check $blankCalendarRejected 'manual runner rejects blank Calendar ID'
}

$adrPaths = @(
    '.swe\02-ADR\ADR-001-codex-native-project-runtime.md',
    '.swe\02-ADR\ADR-002-installed-read-only-connectors.md',
    '.swe\02-ADR\ADR-003-schema-v1-local-state-and-markdown.md'
)
foreach ($adrPath in $adrPaths) {
    $fullAdrPath = Join-Path $repositoryRoot $adrPath
    Assert-Check (Test-Path -LiteralPath $fullAdrPath -PathType Leaf) "ADR exists: $adrPath"
    if (Test-Path -LiteralPath $fullAdrPath -PathType Leaf) {
        Assert-Check ((Get-Content -Raw -LiteralPath $fullAdrPath) -match '(?m)^Status:\s*Accepted\s*$') "ADR accepted: $adrPath"
    }
}

$gmailTest = Join-Path $repositoryRoot '.codex\skills\email-manager\gmail-read-only-intake\scripts\Test-Fixtures.ps1'
$calendarTest = Join-Path $repositoryRoot '.codex\skills\email-manager\calendar-read-only-intake\scripts\Test-Fixtures.ps1'
$stateTest = Join-Path $repositoryRoot '.codex\skills\email-manager\local-correlated-state\scripts\Test-LocalCorrelatedState.ps1'
$briefTest = Join-Path $repositoryRoot '.codex\skills\email-manager\markdown-daily-brief\scripts\Test-MarkdownDailyBrief.ps1'
& powershell -NoProfile -ExecutionPolicy Bypass -File $gmailTest
Assert-Check ($LASTEXITCODE -eq 0) 'Gmail behavior verification suite'
& powershell -NoProfile -ExecutionPolicy Bypass -File $calendarTest
Assert-Check ($LASTEXITCODE -eq 0) 'Calendar behavior verification suite'
& powershell -NoProfile -ExecutionPolicy Bypass -File $stateTest
Assert-Check ($LASTEXITCODE -eq 0) 'state verification suite'
& powershell -NoProfile -ExecutionPolicy Bypass -File $briefTest
Assert-Check ($LASTEXITCODE -eq 0) 'brief verification suite'

if ($failures.Count -gt 0) {
    throw "Phase 1 customization validation failed: $($failures -join ', ')"
}

Write-Output "Phase 1 customization validation passed: $passes structural checks plus embedded state/brief suites."
