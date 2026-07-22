[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$skillRoot = Split-Path -Parent $PSScriptRoot
$renderScript = Join-Path $PSScriptRoot 'New-MarkdownDailyBrief.ps1'
$fixtures = Join-Path $skillRoot 'fixtures'
$stateSkillRoot = Join-Path (Split-Path -Parent $skillRoot) 'local-correlated-state'
$adapterScript = Join-Path $stateSkillRoot 'scripts\Convert-IntakeToStateCandidate.ps1'
$commitScript = Join-Path $stateSkillRoot 'scripts\Commit-CorrelatedState.ps1'
$stateFixtures = Join-Path $stateSkillRoot 'fixtures'
$temporaryRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('email-manager-brief-tests-' + [guid]::NewGuid().ToString('N'))
$passed = 0

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw "ASSERTION_FAILED: $Message" }
}

function Assert-Equal {
    param($Expected, $Actual, [string]$Message)
    if ($Expected -cne $Actual) { throw "ASSERTION_FAILED: $Message. Expected [$Expected], actual [$Actual]" }
}

function Assert-ThrowsCode {
    param([scriptblock]$Action, [string]$Code)
    $caught = $null
    try { & $Action | Out-Null } catch { $caught = $_ }
    Assert-True ($null -ne $caught) "No exception was raised for $Code"
    $caughtText = $caught | Out-String
    Assert-True ($caughtText.Contains($Code)) "Expected error code $Code; actual $caughtText"
}

function Normalize-Newlines {
    param([string]$Text)
    return $Text.Replace("`r`n", "`n").TrimEnd("`n") + "`n"
}

function New-TestStateRoot {
    param([string]$Name, [string]$FixtureName)
    $root = Join-Path (Join-Path (Join-Path $temporaryRoot $Name) '.codex') 'state'
    $correlated = Join-Path $root 'correlated\v1'
    [System.IO.Directory]::CreateDirectory($correlated) | Out-Null
    if (-not [string]::IsNullOrEmpty($FixtureName)) {
        Copy-Item -LiteralPath (Join-Path $fixtures $FixtureName) -Destination (Join-Path $correlated 'records.jsonl')
    }
    return $root
}

function Get-OutputPath {
    param([string]$Root, [string]$Name = '2026-07-21.md')
    return Join-Path (Join-Path $Root 'daily-briefs') $Name
}

function Invoke-Test {
    param([string]$Name, [scriptblock]$Action)
    & $Action
    $script:passed++
    Write-Host "PASS $Name"
}

try {
    Invoke-Test 'BRIEF-POS-001 mixed golden output' {
        $root = New-TestStateRoot 'golden' 'mixed-state-v1.jsonl'
        $output = Get-OutputPath $root
        $result = (& $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21') | ConvertFrom-Json
        Assert-Equal 'written' $result.status 'Renderer status'
        Assert-Equal 'daily-briefs/2026-07-21.md' $result.path 'Contained relative output path'
        $actual = Normalize-Newlines ([System.IO.File]::ReadAllText($output))
        $expected = Normalize-Newlines ([System.IO.File]::ReadAllText((Join-Path $fixtures 'golden\daily-brief-2026-07-21.md')))
        Assert-Equal $expected $actual 'Golden Markdown'
    }

    Invoke-Test 'BRIEF-POS-002 actionable trace fields' {
        $root = New-TestStateRoot 'trace' 'mixed-state-v1.jsonl'
        $output = Get-OutputPath $root
        & $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21' | Out-Null
        $text = [System.IO.File]::ReadAllText($output)
        Assert-True ($text.Contains('Source: `thread-opportunity`')) 'Safe source ID rendered'
        Assert-True ($text.Contains('Why: The interview process is active')) 'Rationale rendered'
        Assert-True ($text.Contains('Next: Prepare role notes')) 'Next action rendered'
        Assert-True ($text.Contains('Confidence: 0.95')) 'Confidence rendered'
        Assert-True ($text.Contains('Risks: client\_unverified')) 'Risk flags rendered safely'
        Assert-True ($text.Contains('## Later Upcoming')) 'Rolling 48-hour third date heading rendered'
        Assert-True ($text.Contains('Source: `event-later`')) 'Second-next-date event remains visible'
    }

    Invoke-Test 'BRIEF-POS-003 deterministic atomic replacement' {
        $root = New-TestStateRoot 'deterministic' 'mixed-state-v1.jsonl'
        $output = Get-OutputPath $root
        & $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21' | Out-Null
        $first = [System.IO.File]::ReadAllBytes($output)
        & $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21' | Out-Null
        $second = [System.IO.File]::ReadAllBytes($output)
        Assert-True ([System.Linq.Enumerable]::SequenceEqual([byte[]]$first, [byte[]]$second)) 'Repeated output is byte equivalent'
        Assert-Equal 0 @(Get-ChildItem -LiteralPath (Split-Path -Parent $output) -File | Where-Object Name -like '.tmp-*').Count 'No partial temp artifacts'
    }

    Invoke-Test 'BRIEF-NEG-001 missing source identity is explicit' {
        $root = New-TestStateRoot 'missing-source' ''
        $statePath = Join-Path $root 'correlated\v1\records.jsonl'
        $records = @(
            '{"schema_version":"1","record_type":"thread","source":"gmail","observed_at":"2026-07-21T12:00:00Z","data":{"title":"Missing trace","last_message_at":"2026-07-21T11:00:00Z","classification":"needs_human_review","priority":"medium","human_review_required":true}}',
            '{"schema_version":"1","record_type":"run","source":"coordinator","source_id":"run-missing-source","observed_at":"2026-07-21T12:01:00Z","data":{"status":"complete","sources":{"gmail":"complete","google_calendar":"complete"}}}'
        )
        [System.IO.File]::WriteAllLines($statePath, $records, [System.Text.UTF8Encoding]::new($false))
        $output = Get-OutputPath $root
        $result = (& $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21') | ConvertFrom-Json
        Assert-True (@($result.warning_codes) -ccontains 'UNSAFE_OR_MISSING_SOURCE_ID') 'Missing trace warning returned'
        Assert-True ([System.IO.File]::ReadAllText($output).Contains('Source: `unknown-source`')) 'Missing source not fabricated'
    }

    Invoke-Test 'BRIEF-NEG-002 partial source warning' {
        $root = New-TestStateRoot 'partial' 'partial-state-v1.jsonl'
        $output = Get-OutputPath $root
        $result = (& $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21') | ConvertFrom-Json
        Assert-Equal 'partial' $result.run_status 'Partial run status'
        Assert-Equal 'failed' $result.calendar_status 'Failed calendar status'
        $text = [System.IO.File]::ReadAllText($output)
        Assert-True ($text.Contains('> [!WARNING]')) 'Prominent warning block'
        Assert-True ($text.Contains('`CALENDAR_FAILED`')) 'Failed source warning code'
        Assert-True ($text.Contains('Available mail item')) 'Available source remains useful'
    }

    Invoke-Test 'BRIEF-NEG-003 hostile Markdown and HTML are inert' {
        $root = New-TestStateRoot 'hostile' 'hostile-state-v1.jsonl'
        $output = Get-OutputPath $root
        & $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21' | Out-Null
        $text = [System.IO.File]::ReadAllText($output)
        Assert-True ($text.Contains('\#\# Injected heading')) 'Heading punctuation escaped'
        Assert-True ($text.Contains('\[click me\]\(https://invalid.example\)')) 'Link syntax escaped'
        Assert-True ($text.Contains('&lt;script&gt;alert\(1\)&lt;/script&gt;')) 'HTML encoded'
        Assert-True ($text -notmatch '(?m)^## Injected heading$|(?m)^# External Action$|<script>') 'No trusted structure injection'
        Assert-Equal 1 @([regex]::Matches($text, '(?m)^## Urgent\r?$')).Count 'Trusted heading count unchanged'
    }

    Invoke-Test 'EXTRA-STATUS-001 untrusted status values are enumerated' {
        $root = New-TestStateRoot 'hostile-status' ''
        $statePath = Join-Path $root 'correlated\v1\records.jsonl'
        $record = '{"schema_version":"1","record_type":"run","source":"coordinator","source_id":"run-hostile-status","observed_at":"2026-07-21T12:00:00Z","data":{"status":"complete\n## Injected Overall","sources":{"gmail":"failed\n# Injected Gmail","google_calendar":"partial](https://invalid.example)"}}}'
        [System.IO.File]::WriteAllText($statePath, $record + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
        $output = Get-OutputPath $root
        $result = (& $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21') | ConvertFrom-Json
        Assert-Equal 'partial' $result.run_status 'Overall status derived from invalid source statuses'
        Assert-Equal 'unknown' $result.gmail_status 'Invalid Gmail status normalized'
        Assert-Equal 'unknown' $result.calendar_status 'Invalid Calendar status normalized'
        Assert-True (@($result.warning_codes) -ccontains 'INVALID_RUN_STATUS') 'Overall invalid status warning'
        Assert-True (@($result.warning_codes) -ccontains 'INVALID_GMAIL_STATUS') 'Gmail invalid status warning'
        Assert-True (@($result.warning_codes) -ccontains 'INVALID_GOOGLE_CALENDAR_STATUS') 'Calendar invalid status warning'
        $text = [System.IO.File]::ReadAllText($output)
        Assert-True ($text.Contains('- Overall run: Partial')) 'Safe derived overall display status'
        Assert-True ($text.Contains('- Gmail: Unknown')) 'Safe Gmail display status'
        Assert-True ($text.Contains('- Calendar: Unknown')) 'Safe Calendar display status'
        Assert-True ($text -notmatch 'Injected Overall|Injected Gmail|invalid\.example') 'Raw untrusted status never rendered'
    }

    Invoke-Test 'EXTRA-RUN-STATUS-001 contradiction renders derived partial status' {
        $root = New-TestStateRoot 'status-contradiction' ''
        $statePath = Join-Path $root 'correlated\v1\records.jsonl'
        $record = '{"schema_version":"1","record_type":"run","source":"coordinator","source_id":"run-contradiction","observed_at":"2026-07-21T12:00:00Z","data":{"status":"complete","sources":{"gmail":"complete","google_calendar":"partial"}}}'
        [System.IO.File]::WriteAllText($statePath, $record + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
        $output = Get-OutputPath $root
        $result = (& $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21') | ConvertFrom-Json
        Assert-Equal 'partial' $result.run_status 'Complete plus partial derives partial'
        Assert-True (@($result.warning_codes) -ccontains 'RUN_STATUS_CONTRADICTION') 'Contradiction warning reported'
        $text = [System.IO.File]::ReadAllText($output)
        Assert-True ($text.Contains('- Overall run: Partial')) 'Derived partial rendered'
        Assert-True ($text -notmatch '- Overall run: Complete') 'Contradictory complete value not rendered'
    }

    Invoke-Test 'EXTRA-RUN-STATUS-002 missing source derives partial status' {
        $root = New-TestStateRoot 'status-missing' ''
        $statePath = Join-Path $root 'correlated\v1\records.jsonl'
        $record = '{"schema_version":"1","record_type":"run","source":"coordinator","source_id":"run-missing-calendar","observed_at":"2026-07-21T12:00:00Z","data":{"status":"partial","sources":{"gmail":"complete"}}}'
        [System.IO.File]::WriteAllText($statePath, $record + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
        $output = Get-OutputPath $root
        $result = (& $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21') | ConvertFrom-Json
        Assert-Equal 'partial' $result.run_status 'Missing Calendar derives partial'
        Assert-Equal 'missing' $result.calendar_status 'Missing Calendar status retained as safe enum'
        Assert-True (@($result.warning_codes) -ccontains 'INVALID_SOURCE_STATUS_SET') 'Incomplete source set warning reported'
        Assert-True (@($result.warning_codes) -ccontains 'MISSING_CALENDAR_STATUS') 'Missing Calendar warning reported'
        $text = [System.IO.File]::ReadAllText($output)
        Assert-True ($text.Contains('- Overall run: Partial')) 'Derived partial rendered for missing source'
        Assert-True ($text.Contains('- Calendar: Missing')) 'Safe missing Calendar status rendered'
    }

    Invoke-Test 'EXTRA-E2E-NULLABLE-001 intake adapter to state to brief preserves uncertainty' {
        $root = New-TestStateRoot 'nullable-e2e' ''
        $caseRoot = Split-Path -Parent (Split-Path -Parent $root)
        $callerTemp = Join-Path $caseRoot 'caller-temp'
        [System.IO.Directory]::CreateDirectory($callerTemp) | Out-Null
        $handoff = Join-Path $callerTemp 'handoff.json'
        $candidate = Join-Path $callerTemp 'candidate.jsonl'
        Copy-Item -LiteralPath (Join-Path $stateFixtures 'intake-handoff-nullable-v1.json') -Destination $handoff
        try {
            & $adapterScript -StateRoot $root -InputPath $handoff -OutputPath $candidate | Out-Null
            & $commitScript -StateRoot $root -InputPath $candidate -RetentionReferenceUtc '2026-07-22T00:00:00Z' | Out-Null
        } finally {
            Remove-Item -LiteralPath $handoff,$candidate -Force -ErrorAction SilentlyContinue
        }
        Assert-True (-not (Test-Path -LiteralPath $handoff) -and -not (Test-Path -LiteralPath $candidate)) 'Caller temporary handoff files cleaned'
        $stateText = [System.IO.File]::ReadAllText((Join-Path $root 'correlated\v1\records.jsonl'))
        Assert-True ($stateText.Contains('"title":null')) 'Null source title remains null in durable state'
        Assert-True ($stateText -notmatch 'Title unavailable|Time unknown') 'Presentation placeholders never persist to state'
        $output = Get-OutputPath $root 'nullable.md'
        $result = (& $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21') | ConvertFrom-Json
        Assert-Equal 'partial' $result.run_status 'Partial Calendar intake remains visible'
        $text = [System.IO.File]::ReadAllText($output)
        Assert-True ($text.Contains('Title unavailable')) 'Null title uses trusted display placeholder'
        Assert-True ($text.Contains('Time unknown')) 'Incomplete event timing uses trusted display placeholder'
        Assert-True ($text.Contains('Reason codes: invalid\_or\_missing\_timing')) 'Timing uncertainty reason remains visible'
        Assert-True ($text.Contains('Risks: timing\_uncertain')) 'Timing risk evidence remains visible'
        Assert-True ($text.Contains('> [!WARNING]')) 'Partial source warning remains prominent'
        Assert-True ($text.Contains('Central all-day deadline')) 'Non-New-York all-day event reaches the brief'
        Assert-True ($text.Contains('All day -- **Central all-day deadline**')) 'All-day event does not render a shifted clock time'
        Assert-True ($text -notmatch '(?m)^- 1:00 AM -- \*\*Central all-day deadline') 'Provider all-day date is not timezone-shifted'
    }

    Invoke-Test 'BRIEF-EDGE-001 empty state is explicit' {
        $root = New-TestStateRoot 'empty' 'empty-state-v1.jsonl'
        $output = Get-OutputPath $root
        & $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21' | Out-Null
        $text = [System.IO.File]::ReadAllText($output)
        Assert-Equal 9 @([regex]::Matches($text, '(?m)^- None\.\r?$')).Count 'Every data section has an empty state'
        Assert-True ($text.Contains('# Daily Brief -- 2026-07-21')) 'Date window rendered'
    }

    Invoke-Test 'EXTRA-MALFORMED-001 malformed line surfaces warning' {
        $root = New-TestStateRoot 'malformed' 'mixed-state-v1.jsonl'
        $statePath = Join-Path $root 'correlated\v1\records.jsonl'
        [System.IO.File]::AppendAllText($statePath, '{broken' + [Environment]::NewLine)
        $output = Get-OutputPath $root
        $result = (& $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21') | ConvertFrom-Json
        Assert-True (@($result.warning_codes) -ccontains 'MALFORMED_STATE_LINE') 'Malformed line reported'
        Assert-True (Test-Path -LiteralPath $output -PathType Leaf) 'Valid records still render'
    }

    Invoke-Test 'BRIEF-EDGE-003 deterministic section limit' {
        $root = New-TestStateRoot 'limit' 'mixed-state-v1.jsonl'
        $output = Get-OutputPath $root
        & $renderScript -StateRoot $root -OutputPath $output -BriefDate '2026-07-21' -ItemLimit 1 | Out-Null
        $text = [System.IO.File]::ReadAllText($output)
        Assert-True ($text.Contains('2 additional item(s) omitted by the deterministic section limit.')) 'Omitted count rendered'
    }

    Invoke-Test 'BRIEF-EDGE-002 traversal and write failure preserve prior output' {
        $root = New-TestStateRoot 'traversal' 'mixed-state-v1.jsonl'
        $validOutput = Get-OutputPath $root
        & $renderScript -StateRoot $root -OutputPath $validOutput -BriefDate '2026-07-21' | Out-Null
        $before = [System.IO.File]::ReadAllBytes($validOutput)
        $escaped = Join-Path (Join-Path $root 'daily-briefs') '..\outside.md'
        Assert-ThrowsCode { & $renderScript -StateRoot $root -OutputPath $escaped -BriefDate '2026-07-21' } 'OUTPUT_OUTSIDE_DAILY_BRIEFS'
        Assert-True ([System.Linq.Enumerable]::SequenceEqual([byte[]]$before, [byte[]][System.IO.File]::ReadAllBytes($validOutput))) 'Traversal rejection preserved prior artifact'
        Assert-ThrowsCode { & $renderScript -StateRoot $root -OutputPath $validOutput -BriefDate '2026-07-21' -FaultInjection before_replace } 'FAULT_INJECTED_BEFORE_REPLACE'
        Assert-True ([System.Linq.Enumerable]::SequenceEqual([byte[]]$before, [byte[]][System.IO.File]::ReadAllBytes($validOutput))) 'Injected write failure preserved prior artifact'
        Assert-Equal 0 @(Get-ChildItem -LiteralPath (Split-Path -Parent $validOutput) -File | Where-Object { $_.Name -like '.tmp-*' -or $_.Name -like '.bak-*' }).Count 'Write failure cleanup leaves no partial files'
    }

    Invoke-Test 'skill bundle structure' {
        foreach ($relative in @('SKILL.md','agents\openai.yaml','references\brief-contract-v1.md','scripts\New-MarkdownDailyBrief.ps1','fixtures\golden\daily-brief-2026-07-21.md')) {
            Assert-True (Test-Path -LiteralPath (Join-Path $skillRoot $relative) -PathType Leaf) "Required resource $relative"
        }
        $skillText = [System.IO.File]::ReadAllText((Join-Path $skillRoot 'SKILL.md'))
        Assert-True ($skillText -match '(?s)^---\r?\nname: markdown-daily-brief\r?\ndescription: .+?\r?\n---') 'Valid minimal frontmatter'
        Assert-True ($skillText -notmatch 'TODO') 'No scaffold TODOs'
        $yaml = [System.IO.File]::ReadAllText((Join-Path $skillRoot 'agents\openai.yaml'))
        Assert-True ($yaml -match '\$markdown-daily-brief') 'Metadata prompt invokes skill explicitly'
    }

    Write-Host "Markdown daily brief verification passed: $passed tests."
} finally {
    if (Test-Path -LiteralPath $temporaryRoot) {
        Remove-Item -LiteralPath $temporaryRoot -Recurse -Force
    }
}
