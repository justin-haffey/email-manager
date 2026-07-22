[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$skillRoot = Split-Path -Parent $PSScriptRoot
$commitScript = Join-Path $PSScriptRoot 'Commit-CorrelatedState.ps1'
$adapterScript = Join-Path $PSScriptRoot 'Convert-IntakeToStateCandidate.ps1'
$fixtures = Join-Path $skillRoot 'fixtures'
$temporaryRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('email-manager-state-tests-' + [guid]::NewGuid().ToString('N'))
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
    try {
        & $Action | Out-Null
    } catch {
        $caught = $_
    }
    Assert-True ($null -ne $caught) "No exception was raised for $Code"
    $caughtText = $caught | Out-String
    Assert-True ($caughtText.Contains($Code)) "Expected error code $Code; actual $caughtText"
}

function New-TestStateRoot {
    param([string]$Name)
    $root = Join-Path (Join-Path (Join-Path $temporaryRoot $Name) '.codex') 'state'
    [System.IO.Directory]::CreateDirectory($root) | Out-Null
    return $root
}

function New-CandidatePath {
    param([string]$StateRoot, [string]$TargetName)
    $caseRoot = Split-Path -Parent (Split-Path -Parent $StateRoot)
    $candidateRoot = Join-Path $caseRoot 'caller-temp'
    [System.IO.Directory]::CreateDirectory($candidateRoot) | Out-Null
    return Join-Path $candidateRoot $TargetName
}

function Copy-FixtureToCandidate {
    param([string]$StateRoot, [string]$FixtureName, [string]$TargetName)
    if ([string]::IsNullOrEmpty($TargetName)) { $TargetName = $FixtureName }
    $target = New-CandidatePath $StateRoot $TargetName
    Copy-Item -LiteralPath (Join-Path $fixtures $FixtureName) -Destination $target
    return $target
}

function Read-StateRecords {
    param([string]$Root)
    $path = Join-Path $Root 'correlated\v1\records.jsonl'
    return @([System.IO.File]::ReadAllLines($path) | Where-Object { $_ } | ForEach-Object { $_ | ConvertFrom-Json })
}

function Invoke-Test {
    param([string]$Name, [scriptblock]$Action)
    & $Action
    $script:passed++
    Write-Host "PASS $Name"
}

try {
    Invoke-Test 'STATE-POS-001 commit and restart' {
        $root = New-TestStateRoot 'positive'
        $inputFile = Copy-FixtureToCandidate $root 'valid-mixed-v1.jsonl'
        $result = (& $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z') | ConvertFrom-Json
        Assert-Equal 'committed' $result.status 'Commit status'
        $records = Read-StateRecords $root
        Assert-Equal 3 $records.Count 'Stored record count'
        $thread = @($records | Where-Object record_type -eq 'thread')[0]
        Assert-Equal 'event-alpha' $thread.data.related_event_ids[0] 'Explicit reciprocal correlation'
        $second = (& $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z') | ConvertFrom-Json
        Assert-Equal 3 $second.stored_count 'Restart state reconstruction'
    }

    Invoke-Test 'STATE-POS-002 replay and deterministic output' {
        $root = New-TestStateRoot 'replay'
        $inputFile = Copy-FixtureToCandidate $root 'valid-mixed-v1.jsonl'
        & $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z' | Out-Null
        $path = Join-Path $root 'correlated\v1\records.jsonl'
        $first = [System.IO.File]::ReadAllBytes($path)
        $result = (& $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z') | ConvertFrom-Json
        $second = [System.IO.File]::ReadAllBytes($path)
        Assert-Equal 3 $result.deduplicated_count 'Replay deduplicated count'
        Assert-True ([System.Linq.Enumerable]::SequenceEqual([byte[]]$first, [byte[]]$second)) 'Replay is byte deterministic'
    }

    Invoke-Test 'STATE-POS-003 explicit correlation carries reason evidence' {
        $root = New-TestStateRoot 'correlation-reason'
        $inputFile = Copy-FixtureToCandidate $root 'valid-mixed-v1.jsonl'
        $result = (& $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z') | ConvertFrom-Json
        Assert-Equal 1 $result.correlated_pair_count 'One reciprocal explicit correlation'
        $records = Read-StateRecords $root
        $thread = @($records | Where-Object record_type -eq 'thread')[0]
        $event = @($records | Where-Object record_type -eq 'event')[0]
        Assert-Equal 'event-alpha' $thread.data.correlation_evidence[0].event_source_id 'Thread evidence names event source ID'
        Assert-Equal 'thread-alpha' $event.data.correlation_evidence[0].thread_source_id 'Event evidence names thread source ID'
        Assert-Equal 'RECIPROCAL_EXPLICIT_SOURCE_REFERENCE' $thread.data.correlation_evidence[0].reason_code 'Thread correlation reason code'
        Assert-Equal 'RECIPROCAL_EXPLICIT_SOURCE_REFERENCE' $event.data.correlation_evidence[0].reason_code 'Event correlation reason code'
    }

    Invoke-Test 'STATE-NEG-001 required field validation' {
        $root = New-TestStateRoot 'invalid-required'
        $inputFile = Copy-FixtureToCandidate $root 'invalid-required-v1.jsonl'
        Assert-ThrowsCode { & $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z' } 'INVALID_DATA'
        Assert-True (-not (Test-Path (Join-Path $root 'correlated\v1\records.jsonl'))) 'Rejected input did not create state'
    }

    Invoke-Test 'STATE-NEG-002 weak evidence stays unlinked' {
        $root = New-TestStateRoot 'weak'
        $inputFile = Copy-FixtureToCandidate $root 'weak-correlation-v1.jsonl'
        $result = (& $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z') | ConvertFrom-Json
        Assert-Equal 0 $result.correlated_pair_count 'Weak correlation count'
        $serialized = [System.IO.File]::ReadAllText((Join-Path $root 'correlated\v1\records.jsonl'))
        Assert-True ($serialized -notmatch 'related_thread_ids|related_event_ids') 'Similarity did not create relationship'
    }

    Invoke-Test 'STATE-NEG-003 privacy rejection' {
        $root = New-TestStateRoot 'privacy'
        $inputFile = Copy-FixtureToCandidate $root 'privacy-rejected-v1.jsonl'
        Assert-True (-not $inputFile.StartsWith($root + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) 'Sensitive candidate is outside durable state'
        try {
            Assert-ThrowsCode { & $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z' } 'PROHIBITED_FIELD'
        } finally {
            Remove-Item -LiteralPath $inputFile -Force -ErrorAction SilentlyContinue
        }
        Assert-True (-not (Test-Path -LiteralPath $inputFile)) 'Caller cleanup removes rejected sensitive candidate'
        $allFiles = @(Get-ChildItem -LiteralPath $root -Recurse -File)
        foreach ($file in $allFiles) {
            $content = [System.IO.File]::ReadAllText($file.FullName)
            Assert-True ($content -notmatch 'synthetic-secret-value|000-12-3456') 'Sensitive fixture not persisted'
        }
    }

    Invoke-Test 'STATE-EDGE-001 input order is deterministic' {
        $rootA = New-TestStateRoot 'order-a'
        $rootB = New-TestStateRoot 'order-b'
        $inputA = Copy-FixtureToCandidate $rootA 'valid-mixed-v1.jsonl'
        $inputB = New-CandidatePath $rootB 'reverse.jsonl'
        $lines = [System.IO.File]::ReadAllLines((Join-Path $fixtures 'valid-mixed-v1.jsonl'))
        [array]::Reverse($lines)
        [System.IO.File]::WriteAllLines($inputB, $lines, [System.Text.UTF8Encoding]::new($false))
        & $commitScript -StateRoot $rootA -InputPath $inputA -RetentionReferenceUtc '2026-07-22T00:00:00Z' | Out-Null
        & $commitScript -StateRoot $rootB -InputPath $inputB -RetentionReferenceUtc '2026-07-22T00:00:00Z' | Out-Null
        Assert-Equal ([System.IO.File]::ReadAllText((Join-Path $rootA 'correlated\v1\records.jsonl'))) ([System.IO.File]::ReadAllText((Join-Path $rootB 'correlated\v1\records.jsonl'))) 'Order-independent output'
    }

    Invoke-Test 'STATE-EDGE-002 atomic interruption and malformed state preserve prior state' {
        $root = New-TestStateRoot 'malformed'
        $valid = Copy-FixtureToCandidate $root 'valid-mixed-v1.jsonl'
        & $commitScript -StateRoot $root -InputPath $valid -RetentionReferenceUtc '2026-07-22T00:00:00Z' | Out-Null
        $statePath = Join-Path $root 'correlated\v1\records.jsonl'
        $before = [System.IO.File]::ReadAllBytes($statePath)
        $malformed = Copy-FixtureToCandidate $root 'malformed.jsonl'
        Assert-ThrowsCode { & $commitScript -StateRoot $root -InputPath $malformed -RetentionReferenceUtc '2026-07-22T00:00:00Z' } 'MALFORMED_JSON'
        Assert-True ([System.Linq.Enumerable]::SequenceEqual([byte[]]$before, [byte[]][System.IO.File]::ReadAllBytes($statePath))) 'Malformed input preserved valid state'
        Assert-ThrowsCode { & $commitScript -StateRoot $root -InputPath $valid -RetentionReferenceUtc '2026-07-22T00:00:00Z' -FaultInjection before_replace } 'FAULT_INJECTED_BEFORE_REPLACE'
        Assert-True ([System.Linq.Enumerable]::SequenceEqual([byte[]]$before, [byte[]][System.IO.File]::ReadAllBytes($statePath))) 'Injected interruption preserved prior state'
        & $commitScript -StateRoot $root -InputPath $valid -RetentionReferenceUtc '2026-07-22T00:00:00Z' | Out-Null
        Assert-True ([System.Linq.Enumerable]::SequenceEqual([byte[]]$before, [byte[]][System.IO.File]::ReadAllBytes($statePath))) 'Replay after interruption is deterministic'
        Assert-Equal 0 @(Get-ChildItem -LiteralPath (Split-Path -Parent $statePath) -File | Where-Object { $_.Name -like '.tmp-*' -or $_.Name -like '.bak-*' }).Count 'Fault cleanup leaves no partial files'
        [System.IO.File]::AppendAllText($statePath, '{broken' + [Environment]::NewLine)
        Assert-ThrowsCode { & $commitScript -StateRoot $root -InputPath $valid -RetentionReferenceUtc '2026-07-22T00:00:00Z' } 'EXISTING_STATE_INVALID'
    }

    Invoke-Test 'STATE-EDGE-003 unsupported future schema gives migration and rollback guidance' {
        $root = New-TestStateRoot 'unsupported'
        $inputFile = Copy-FixtureToCandidate $root 'unsupported-v2.jsonl'
        $caught = $null
        try { & $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z' | Out-Null } catch { $caught = $_ }
        Assert-True ($null -ne $caught) 'Future schema is rejected'
        $caughtText = $caught | Out-String
        Assert-True ($caughtText.Contains('UNSUPPORTED_SCHEMA')) 'Unsupported schema code reported'
        Assert-True ($caughtText.Contains('MIGRATE_OR_ROLL_BACK')) 'Actionable migration or rollback action reported'
        Assert-True ($caughtText.Contains('approved migration')) 'Migration guidance reported'
        Assert-True ($caughtText.Contains('restore the last supported')) 'Rollback/restore guidance reported'
        Assert-True (-not (Test-Path (Join-Path $root 'correlated\v1\records.jsonl'))) 'Future schema does not mutate state'
    }

    Invoke-Test 'EXTRA-RUN-STATUS-001 contradictory overall status is rejected' {
        $root = New-TestStateRoot 'status-contradiction'
        $inputFile = New-CandidatePath $root 'contradiction.jsonl'
        $record = '{"schema_version":"1","record_type":"run","source":"coordinator","source_id":"run-contradiction","observed_at":"2026-07-21T12:00:00Z","data":{"status":"complete","sources":{"gmail":"complete","google_calendar":"partial"}}}'
        [System.IO.File]::WriteAllText($inputFile, $record + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
        Assert-ThrowsCode { & $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z' } 'RUN_STATUS_CONTRADICTION'
        Assert-True (-not (Test-Path (Join-Path $root 'correlated\v1\records.jsonl'))) 'Contradiction does not mutate state'
    }

    Invoke-Test 'EXTRA-RUN-STATUS-002 missing source status is rejected' {
        $root = New-TestStateRoot 'status-missing'
        $inputFile = New-CandidatePath $root 'missing-source.jsonl'
        $record = '{"schema_version":"1","record_type":"run","source":"coordinator","source_id":"run-missing","observed_at":"2026-07-21T12:00:00Z","data":{"status":"partial","sources":{"gmail":"complete"}}}'
        [System.IO.File]::WriteAllText($inputFile, $record + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
        Assert-ThrowsCode { & $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z' } 'INVALID_DATA'
        Assert-True (-not (Test-Path (Join-Path $root 'correlated\v1\records.jsonl'))) 'Missing source does not mutate state'
    }

    Invoke-Test 'EXTRA-HANDOFF-001 nullable intake maps and commits without invention' {
        $root = New-TestStateRoot 'nullable-handoff'
        $handoff = Copy-FixtureToCandidate $root 'intake-handoff-nullable-v1.json'
        $candidate = New-CandidatePath $root 'adapted.jsonl'
        $adapted = (& $adapterScript -StateRoot $root -InputPath $handoff -OutputPath $candidate) | ConvertFrom-Json
        Assert-Equal 'partial' $adapted.run_status 'Adapter derives partial run'
        & $commitScript -StateRoot $root -InputPath $candidate -RetentionReferenceUtc '2026-07-22T00:00:00Z' | Out-Null
        $records = Read-StateRecords $root
        $thread = @($records | Where-Object record_type -eq 'thread')[0]
        $event = @($records | Where-Object { $_.record_type -eq 'event' -and $_.data.event_id -eq 'ce-incomplete' })[0]
        Assert-True ($null -eq $thread.data.title) 'Nullable Gmail subject remains null'
        Assert-Equal 'insufficient_evidence' $thread.data.reason_codes[0] 'Gmail reason evidence preserved'
        Assert-Equal 'partial_source' $thread.data.risk_flags[0] 'Gmail risk evidence preserved'
        Assert-Equal 'gm-null-subject' $thread.data.message_ids[0] 'Gmail message ID preserved'
        Assert-Equal 'needs_human_review' $thread.data.review_status 'Gmail review status preserved'
        Assert-True ($null -eq $event.data.title -and $null -eq $event.data.start -and $null -eq $event.data.end -and $null -eq $event.data.timezone) 'Incomplete Calendar facts remain null'
        Assert-Equal 'cal-primary-synthetic' $event.data.calendar_id 'Calendar ID preserved'
        Assert-Equal 'ce-incomplete' $event.data.event_id 'Event ID preserved'
        Assert-Equal 'invalid_or_missing_timing' $event.data.reason_codes[0] 'Calendar reason evidence preserved'
        Assert-Equal 'timing_uncertain' $event.data.risk_flags[0] 'Calendar risk evidence preserved'
        Assert-Equal 'unknown' $event.data.response_status 'Calendar response status preserved'
        $allDay = @($records | Where-Object { $_.record_type -eq 'event' -and $_.data.event_id -eq 'ce-all-day-central' })[0]
        Assert-True ([bool]$allDay.data.is_all_day) 'All-day semantics preserved'
        Assert-Equal '2026-07-22' $allDay.data.start_original 'All-day original start preserved'
        Assert-Equal '2026-07-22T00:00:00.0000000-05:00' $allDay.data.start 'Chicago all-day start resolves with provider offset'
        Assert-Equal '2026-07-23T00:00:00.0000000-05:00' $allDay.data.end 'Chicago all-day end resolves with provider offset'
        $malformed = @($records | Where-Object { $_.record_type -eq 'event' -and $_.data.event_id -eq 'ce-malformed-time' })[0]
        Assert-True ($null -eq $malformed.data.start -and $null -eq $malformed.data.end) 'Malformed uncertain timing maps to null'
        Assert-True ($null -eq $malformed.data.start_original -and $null -eq $malformed.data.end_original) 'Malformed time text is not persisted'
        $negative = @($records | Where-Object { $_.record_type -eq 'event' -and $_.data.event_id -eq 'ce-negative-duration' })[0]
        Assert-True ($null -eq $negative.data.start -and $null -eq $negative.data.end) 'Non-positive uncertain interval cannot enter calendar selection'
        Assert-Equal '2026-07-22T10:00:00-04:00' $negative.data.start_original 'Safe parseable negative start remains audit evidence'
    }

    Invoke-Test 'EXTRA-HANDOFF-002 inconsistent known nullable event is rejected' {
        $root = New-TestStateRoot 'invalid-known-handoff'
        $handoff = Copy-FixtureToCandidate $root 'intake-handoff-invalid-known-v1.json'
        $candidate = New-CandidatePath $root 'invalid-adapted.jsonl'
        Assert-ThrowsCode { & $adapterScript -StateRoot $root -InputPath $handoff -OutputPath $candidate } 'INCONSISTENT_NULLABLE_EVENT'
        Assert-True (-not (Test-Path -LiteralPath $candidate)) 'Invalid known event creates no state candidate'
        $direct = New-CandidatePath $root 'direct-invalid.jsonl'
        $record = '{"schema_version":"1","record_type":"event","source":"google_calendar","source_id":"known-null","observed_at":"2026-07-21T12:00:00Z","data":{"title":"Known event","start":"2026-07-22T10:00:00-04:00","end":null,"timezone":"America/New_York","classification":"interview","priority":"high","conflict_status":"none","human_review_required":true}}'
        [System.IO.File]::WriteAllText($direct,$record + [Environment]::NewLine,[System.Text.UTF8Encoding]::new($false))
        Assert-ThrowsCode { & $commitScript -StateRoot $root -InputPath $direct -RetentionReferenceUtc '2026-07-22T00:00:00Z' } 'INVALID_DATA'
        $negative = New-CandidatePath $root 'direct-negative-unknown.jsonl'
        $negativeRecord = '{"schema_version":"1","record_type":"event","source":"google_calendar","source_id":"unknown-negative","observed_at":"2026-07-21T12:00:00Z","data":{"title":"Unknown timing","start":"2026-07-22T10:00:00-04:00","end":"2026-07-22T09:00:00-04:00","timezone":"America/New_York","classification":"unknown_or_needs_review","priority":"medium","conflict_status":"unknown","human_review_required":true,"reason_codes":["invalid_or_missing_timing"],"risk_flags":["timing_uncertain"]}}'
        [System.IO.File]::WriteAllText($negative,$negativeRecord + [Environment]::NewLine,[System.Text.UTF8Encoding]::new($false))
        & $commitScript -StateRoot $root -InputPath $negative -RetentionReferenceUtc '2026-07-22T00:00:00Z' | Out-Null
        $storedNegative = @(Read-StateRecords $root | Where-Object source_id -eq 'unknown-negative')[0]
        Assert-True ($null -eq $storedNegative.data.start -and $null -eq $storedNegative.data.end) 'State normalizes non-positive uncertain interval to null instants'
    }

    Invoke-Test 'EXTRA-HANDOFF-004 long provider event ID is preserved behind hashed envelope ID' {
        $root = New-TestStateRoot 'long-provider-id'
        $handoff = New-CandidatePath $root 'long-provider-id.json'
        $candidate = New-CandidatePath $root 'long-provider-id.jsonl'
        $longId = 'provider-' + ('a' * 240)
        $payload = [ordered]@{
            schema_version = 'intake-handoff-v1'; run_id = 'run-long-provider-id'; observed_at = '2026-07-21T12:00:00-04:00'
            gmail = [ordered]@{ status = 'complete'; warnings = @(); threads = @() }
            google_calendar = [ordered]@{ status = 'complete'; warnings = @(); events = @([ordered]@{
                source = 'google_calendar'; calendar_id = 'primary'; event_id = $longId
                instance_key = 'primary|' + $longId + '|2026-07-22T10:00:00-04:00'
                title = 'Long provider ID'; start_original = '2026-07-22T10:00:00-04:00'; end_original = '2026-07-22T10:30:00-04:00'
                timezone = $null; is_all_day = $false; priority = 'medium'; response_status = 'accepted'
                classification = 'tentative_hold'; reasons = @('hold_signal'); risks = @(); sensitivity = 'normal'
                review_status = 'needs_human_review'; human_review_required = $true; conflict_status = 'none'; conflict_with = @(); cancelled = $false
            }) }
        }
        [System.IO.File]::WriteAllText($handoff,($payload | ConvertTo-Json -Depth 12),[System.Text.UTF8Encoding]::new($false))
        & $adapterScript -StateRoot $root -InputPath $handoff -OutputPath $candidate | Out-Null
        & $commitScript -StateRoot $root -InputPath $candidate -RetentionReferenceUtc '2026-07-22T00:00:00Z' | Out-Null
        $event = @(Read-StateRecords $root | Where-Object record_type -eq 'event')[0]
        Assert-Equal $longId $event.data.event_id 'Long provider ID preserved in event data'
        Assert-True ($event.source_id -match '^gcal-[a-f0-9]{32}$') 'Envelope uses bounded deterministic hash'
        Assert-True ($null -eq $event.data.timezone) 'Timed event preserves absent provider zone when offsets resolve timing'
    }

    Invoke-Test 'EXTRA-HANDOFF-003 sensitive string rejection preserves candidate' {
        $root = New-TestStateRoot 'adapter-privacy'
        $handoff = Copy-FixtureToCandidate $root 'intake-handoff-nullable-v1.json'
        $candidate = New-CandidatePath $root 'privacy-output.jsonl'
        [System.IO.File]::WriteAllText($candidate,'prior-safe-candidate',[System.Text.UTF8Encoding]::new($false))
        $hostile = [System.IO.File]::ReadAllText($handoff).Replace('"subject": null','"subject": "Bearer synthetic-token-value"')
        [System.IO.File]::WriteAllText($handoff,$hostile,[System.Text.UTF8Encoding]::new($false))
        Assert-ThrowsCode { & $adapterScript -StateRoot $root -InputPath $handoff -OutputPath $candidate } 'PROHIBITED_INTAKE_VALUE'
        Assert-Equal 'prior-safe-candidate' ([System.IO.File]::ReadAllText($candidate)) 'Rejected sensitive handoff preserves prior candidate'
        Assert-True (-not (Test-Path (Join-Path $root 'correlated\v1\records.jsonl'))) 'Sensitive handoff never reaches durable state'
    }

    Invoke-Test 'EXTRA-RETENTION-001 retention default and override' {
        $root = New-TestStateRoot 'retention'
        $inputFile = New-CandidatePath $root 'old.jsonl'
        $old = '{"schema_version":"1","record_type":"run","source":"coordinator","source_id":"old-run","observed_at":"2026-06-01T00:00:00Z","data":{"status":"complete","sources":{"gmail":"complete","google_calendar":"complete"}}}'
        [System.IO.File]::WriteAllText($inputFile, $old + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
        $result = (& $commitScript -StateRoot $root -InputPath $inputFile -RetentionReferenceUtc '2026-07-22T00:00:00Z') | ConvertFrom-Json
        Assert-Equal 30 $result.retention_days 'Documented default retention'
        Assert-Equal 1 $result.expired_count 'Expired record removed'
        Assert-Equal 0 $result.stored_count 'No expired state retained'
    }

    Invoke-Test 'EXTRA-PATH-001 durable-state candidate rejection' {
        $root = New-TestStateRoot 'traversal'
        $inside = Join-Path $root 'candidate.jsonl'
        Copy-Item -LiteralPath (Join-Path $fixtures 'valid-mixed-v1.jsonl') -Destination $inside
        Assert-ThrowsCode { & $commitScript -StateRoot $root -InputPath $inside -RetentionReferenceUtc '2026-07-22T00:00:00Z' } 'INPUT_INSIDE_STATE_ROOT'
        Assert-True (-not (Test-Path (Join-Path $root 'correlated\v1\records.jsonl'))) 'Contained candidate rejected before commit'
        Remove-Item -LiteralPath $inside -Force
        Assert-True (-not (Test-Path -LiteralPath $inside)) 'Caller removes rejected contained candidate'
        $outside = Copy-FixtureToCandidate $root 'valid-mixed-v1.jsonl' 'outside.jsonl'
        $escapedRoot = Join-Path $root '..\outside'
        Assert-ThrowsCode { & $commitScript -StateRoot $escapedRoot -InputPath $outside -RetentionReferenceUtc '2026-07-22T00:00:00Z' } 'INVALID_STATE_ROOT'
    }

    Invoke-Test 'skill bundle structure' {
        foreach ($relative in @('SKILL.md','agents\openai.yaml','references\state-schema-v1.md','references\intake-adapter-v1.md','scripts\Commit-CorrelatedState.ps1','scripts\Convert-IntakeToStateCandidate.ps1','fixtures\invalid-required-v1.jsonl','fixtures\intake-handoff-nullable-v1.json')) {
            Assert-True (Test-Path -LiteralPath (Join-Path $skillRoot $relative) -PathType Leaf) "Required resource $relative"
        }
        $skillText = [System.IO.File]::ReadAllText((Join-Path $skillRoot 'SKILL.md'))
        Assert-True ($skillText -match '(?s)^---\r?\nname: local-correlated-state\r?\ndescription: .+?\r?\n---') 'Valid minimal frontmatter'
        Assert-True ($skillText -notmatch 'TODO') 'No scaffold TODOs'
        $yaml = [System.IO.File]::ReadAllText((Join-Path $skillRoot 'agents\openai.yaml'))
        Assert-True ($yaml -match '\$local-correlated-state') 'Metadata prompt invokes skill explicitly'
    }

    Write-Host "Local correlated state verification passed: $passed tests."
} finally {
    if (Test-Path -LiteralPath $temporaryRoot) {
        Remove-Item -LiteralPath $temporaryRoot -Recurse -Force
    }
}
