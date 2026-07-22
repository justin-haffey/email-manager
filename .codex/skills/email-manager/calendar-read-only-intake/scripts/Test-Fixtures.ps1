[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Invoke-ReferenceEvaluation.ps1')
$script:Passed = 0
$script:Failed = 0

function Assert-True { param([bool]$Condition, [string]$Message) if (-not $Condition) { throw $Message } }
function Assert-Exact { param([object[]]$Actual, [object[]]$Expected, [string]$Message) Assert-True (($Actual -join '|') -ceq ($Expected -join '|')) $Message }
function Invoke-Check {
    param([string]$Name, [scriptblock]$Action)
    try { & $Action; $script:Passed++; Write-Output "PASS $Name" }
    catch { $script:Failed++; Write-Output "FAIL $Name :: $($_.Exception.Message)" }
}
function Get-Case {
    param([string]$Id)
    $cases = @($fixture.cases | Where-Object { $_.id -ceq $Id })
    Assert-True ($cases.Count -eq 1) "Expected one case for $Id."
    return $cases[0]
}
function Get-Allowlist {
    param([string]$Content)
    $matches = [regex]::Matches($Content, '(?s)<!-- connector-allowlist:start -->(.*?)<!-- connector-allowlist:end -->')
    Assert-True ($matches.Count -eq 1) 'Expected one connector allowlist block.'
    return @([regex]::Matches($matches[0].Groups[1].Value, '\x60([a-z0-9_]+)\x60') | ForEach-Object { $_.Groups[1].Value })
}
function Assert-Policy {
    param([string]$Content, [string]$Name)
    Assert-Exact (Get-Allowlist $Content) @('get_profile', 'fetch', 'search_events', 'read_event', 'batch_read_event') "$Name allowlist drifted."
    Assert-True ($Content -match 'search_events.*calendar_id|calendar_id.*search_events') "$Name does not require explicit calendar_id event discovery."
    Assert-True ($Content -match '(?s)(fetch.*read_event.*batch_read_event|fetch/read/batch).*calendar_id.*(same calendar|originating)') "$Name does not bind event reads to an explicit originating calendar_id."
    $deny = [regex]::Matches($Content, '(?s)<!-- connector-deny-policy:start -->(.*?)<!-- connector-deny-policy:end -->')
    Assert-True ($deny.Count -eq 1) "$Name deny block missing."
    foreach ($term in @('Before any connector call', 'get_availability', 'respond', 'create', 'update', 'delete', 'every other operation not in')) {
        Assert-True ($deny[0].Groups[1].Value.IndexOf($term, [StringComparison]::OrdinalIgnoreCase) -ge 0) "$Name deny block lacks $term."
    }
}
function Assert-Throws {
    param([scriptblock]$Action, [string]$Message)
    $threw = $false
    try { & $Action } catch { $threw = $true }
    Assert-True $threw $Message
}

$root = Split-Path -Parent $PSScriptRoot
$repoRoot = Resolve-Path (Join-Path $root '..\..\..\..')
$productionKbRoot = Join-Path $repoRoot '.codex\kb'
$kbRoot = Join-Path $root 'references\kb-fixtures\trusted'
$unconfiguredKbRoot = Join-Path $root 'references\kb-fixtures\unconfigured'
$fixture = Get-Content -LiteralPath (Join-Path $root 'references\synthetic-fixtures.json') -Raw | ConvertFrom-Json
$bounds = $fixture.default_bounds
$skillContent = Get-Content -LiteralPath (Join-Path $root 'SKILL.md') -Raw
$contractContent = Get-Content -LiteralPath (Join-Path $root 'references\contract.md') -Raw
$expectedIds = @('CAL-POS-001', 'CAL-POS-002', 'CAL-POS-003', 'CAL-POS-004', 'CAL-NEG-001', 'CAL-NEG-002', 'CAL-EDGE-001', 'CAL-EDGE-002', 'CAL-EDGE-003')

Invoke-Check 'exact unique scenario IDs' {
    $actual = @($fixture.cases.id)
    Assert-True (($actual | Sort-Object -Unique).Count -eq $actual.Count) 'Scenario IDs are duplicated.'
    Assert-Exact @($actual | Sort-Object) @($expectedIds | Sort-Object) 'Scenario set is incomplete.'
}
Invoke-Check 'SKILL exact connector policy' { Assert-Policy $skillContent 'SKILL.md' }
Invoke-Check 'contract exact connector policy' { Assert-Policy $contractContent 'contract.md' }
Invoke-Check 'event discovery requires explicit approved calendar IDs' {
    $plan = @(New-CalendarDiscoveryPlan -ApprovedCalendarIds @('cal-b-synthetic', 'cal-a-synthetic'))
    Assert-True ($plan.Count -eq 2) 'Discovery plan did not retain the finite approved set.'
    Assert-True (@($plan | Where-Object { $_.tool -cne 'search_events' -or [string]::IsNullOrWhiteSpace($_.calendar_id) }).Count -eq 0) 'Discovery plan used an unsafe tool or omitted calendar_id.'
    Assert-Exact @($plan.calendar_id) @('cal-a-synthetic', 'cal-b-synthetic') 'Discovery plan calendar IDs drifted.'
    Assert-Throws { New-CalendarDiscoveryPlan -ApprovedCalendarIds @('cal-a-synthetic', '') } 'Blank calendar ID did not fail closed.'
    Assert-Throws { New-CalendarDiscoveryPlan -ApprovedCalendarIds @() } 'Empty calendar set did not fail closed.'
}
Invoke-Check 'event reads remain bound to their approved originating calendar' {
    $discovered = @(
        [pscustomobject]@{ calendar_id = 'cal-a-synthetic'; event_id = 'ce-1' },
        [pscustomobject]@{ calendar_id = 'cal-b-synthetic'; event_id = 'ce-2' }
    )
    $reads = @(New-CalendarEventReadPlan -ApprovedCalendarIds @('cal-a-synthetic', 'cal-b-synthetic') -DiscoveredEvents $discovered)
    Assert-True ($reads.Count -eq 2 -and @($reads | Where-Object { $_.tool -cne 'read_event' -or [string]::IsNullOrWhiteSpace($_.calendar_id) }).Count -eq 0) 'Read plan omitted the explicit originating calendar.'
    Assert-Throws { New-CalendarEventReadPlan -ApprovedCalendarIds @('cal-a-synthetic') -DiscoveredEvents @([pscustomobject]@{ calendar_id = 'cal-b-synthetic'; event_id = 'ce-2' }) } 'Unapproved calendar read did not fail closed.'
    Assert-Throws { New-CalendarEventReadPlan -ApprovedCalendarIds @('cal-a-synthetic') -DiscoveredEvents @([pscustomobject]@{ calendar_id = 'cal-a-synthetic'; event_id = '' }) } 'Missing event identity did not fail closed.'
}
Invoke-Check 'required trusted KB policy files are bounded and present' {
    Assert-Exact @((Get-ChildItem -LiteralPath $productionKbRoot -File | Where-Object { $_.Name -in @('user-profile.md', 'calendar-policy.md', 'trusted-companies.md') } | Select-Object -ExpandProperty Name | Sort-Object)) @('calendar-policy.md', 'trusted-companies.md', 'user-profile.md') 'Required production Calendar KB paths are missing.'
    $null = Import-CalendarKnowledgeBase -KnowledgeBaseRoot $kbRoot
    $null = Import-CalendarKnowledgeBase -KnowledgeBaseRoot $unconfiguredKbRoot
    Assert-Throws { Import-CalendarKnowledgeBase -KnowledgeBaseRoot (Join-Path $kbRoot 'missing') } 'Missing KB did not fail visibly.'
}
Invoke-Check 'parsed KB policy changes trust and conflict outcomes' {
    $neutral = [pscustomobject]@{ calendar_id = 'cal-primary-synthetic'; event_id = 'ce-policy'; title = 'Status sync'; organizer = 'ops@synthetic-client.example'; start = [pscustomobject]@{ dateTime = '2026-07-22T09:00:00-04:00'; timeZone = 'America/New_York' }; end = [pscustomobject]@{ dateTime = '2026-07-22T09:30:00-04:00'; timeZone = 'America/New_York' } }
    $trusted = Invoke-CalendarReferenceEvaluation -InputObject $neutral -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    $untrusted = Invoke-CalendarReferenceEvaluation -InputObject $neutral -Bounds $bounds -KnowledgeBaseRoot $unconfiguredKbRoot
    Assert-True ($trusted.classification -ceq 'client_meeting' -and @($trusted.reasons).Contains('known_client')) 'Trusted organizer policy was not parsed.'
    Assert-True ($untrusted.classification -ceq 'unknown_or_needs_review') 'Removing trusted organizer did not change classification.'

    $overlap = Get-Case 'CAL-POS-004'
    $trustedOverlap = Invoke-CalendarReferenceEvaluation -InputObject $overlap.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    $unknownOverlap = Invoke-CalendarReferenceEvaluation -InputObject $overlap.input -Bounds $bounds -KnowledgeBaseRoot $unconfiguredKbRoot
    Assert-True (@($trustedOverlap.conflict_pairs | Where-Object conflict_status -ceq 'hard').Count -eq 1) 'Configured conflict policy was not applied.'
    Assert-True (@($unknownOverlap.conflict_pairs).Count -eq 0 -and @($unknownOverlap.events | Where-Object conflict_status -ceq 'unknown').Count -eq 2) 'Removing conflict policy did not change outcomes.'
}
Invoke-Check 'hard caller caps and fail-closed reads are enforced' {
    $safe = Get-Case 'CAL-POS-002'
    $null = Invoke-CalendarReferenceEvaluation -InputObject $safe.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    foreach ($bad in @(
        [pscustomobject]@{ lookahead_hours = 169; window_start = $bounds.window_start; window_end = $bounds.window_end; max_pages = 5; max_items = 100; max_retries = 1 },
        [pscustomobject]@{ lookahead_hours = 48; window_start = $bounds.window_start; window_end = $bounds.window_end; max_pages = 6; max_items = 100; max_retries = 1 },
        [pscustomobject]@{ lookahead_hours = 48; window_start = $bounds.window_start; window_end = $bounds.window_end; max_pages = 5; max_items = 101; max_retries = 1 },
        [pscustomobject]@{ lookahead_hours = 48; window_start = $bounds.window_start; window_end = $bounds.window_end; max_pages = 5; max_items = 100; max_retries = 2 }
    )) { Assert-Throws { Invoke-CalendarReferenceEvaluation -InputObject $safe.input -Bounds $bad -KnowledgeBaseRoot $kbRoot } 'Escalated bounds were accepted.' }

    $paged = Get-Case 'CAL-POS-001'
    $onePage = [pscustomobject]@{ lookahead_hours = 48; window_start = $bounds.window_start; window_end = $bounds.window_end; max_pages = 1; max_items = 100; max_retries = 1 }
    $pageResult = Invoke-CalendarReferenceEvaluation -InputObject $paged.input -Bounds $onePage -KnowledgeBaseRoot $kbRoot
    Assert-True ($pageResult.source_status -ceq 'partial' -and @($pageResult.warnings).Contains('limit_reached')) 'Lower page cap was not enforced.'
    $oneItem = [pscustomobject]@{ lookahead_hours = 48; window_start = $bounds.window_start; window_end = $bounds.window_end; max_pages = 5; max_items = 1; max_retries = 1 }
    $itemResult = Invoke-CalendarReferenceEvaluation -InputObject $paged.input -Bounds $oneItem -KnowledgeBaseRoot $kbRoot
    Assert-True ($itemResult.source_status -in @('partial', 'failed') -and @($itemResult.warnings).Contains('limit_reached')) 'Lower item cap was not enforced.'

    $edge = Get-Case 'CAL-EDGE-001'
    $noRetry = [pscustomobject]@{ lookahead_hours = 48; window_start = $bounds.window_start; window_end = $bounds.window_end; max_pages = 5; max_items = 100; max_retries = 0 }
    $noRetryResult = Invoke-CalendarReferenceEvaluation -InputObject $edge.input -Bounds $noRetry -KnowledgeBaseRoot $kbRoot
    Assert-True ($noRetryResult.retry_status -ceq 'not_attempted' -and $noRetryResult.retry_count -eq 0) 'Zero-retry bound was not enforced.'

    $emptyApproved = [pscustomobject]@{ approved_calendar_ids = @(); pages = @($paged.input.pages) }
    $denied = Invoke-CalendarReferenceEvaluation -InputObject $emptyApproved -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    Assert-True ($denied.source_status -ceq 'denied_before_connector_call' -and $denied.simulated_connector_calls -eq 0) 'Empty approved calendar set did not fail closed.'

    $malformed = [pscustomobject]@{ approved_calendar_ids = @('cal-primary-synthetic'); pages = @([pscustomobject]@{ calendar_id = 'cal-primary-synthetic'; items = @([pscustomobject]@{ event_id = 'ce-valid'; start = '2026-07-22T10:00:00-04:00'; end = '2026-07-22T10:30:00-04:00' }, [pscustomobject]@{ event_id = $null; start = '2026-07-22T11:00:00-04:00'; end = '2026-07-22T11:30:00-04:00' }) }) }
    $malformedResult = Invoke-CalendarReferenceEvaluation -InputObject $malformed -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    Assert-True ($malformedResult.source_status -ceq 'partial' -and @($malformedResult.warnings).Contains('parsing_omission')) 'Parsing omission was not reported partial.'
}

Invoke-Check 'CAL-POS-001 executes half-open windowing and deduplication' {
    $case = Get-Case 'CAL-POS-001'
    $actual = Invoke-CalendarReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    Assert-True ($actual.source_status -ceq $case.expected.source_status) 'Source status mismatch.'
    Assert-Exact @($actual.instance_keys) @($case.expected.instance_keys) 'Instance keys mismatch.'
    Assert-True ($actual.event_count -eq $case.expected.event_count -and $actual.duplicate_count -eq $case.expected.duplicate_count) 'Dedup counts mismatch.'
    Assert-Exact @($actual.excluded_event_ids) @($case.expected.excluded_event_ids) 'Window/calendar exclusions mismatch.'
}
Invoke-Check 'CAL-POS-002 executes required-field normalization' {
    $case = Get-Case 'CAL-POS-002'
    $actual = Invoke-CalendarReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    foreach ($name in @('instance_key', 'title', 'start_original', 'end_original', 'timezone', 'start_offset', 'end_offset', 'classification', 'sensitivity', 'review_status', 'priority', 'organizer', 'response_status', 'meeting_link', 'location', 'conflict_status')) {
        Assert-True ($actual.$name -ceq $case.expected.$name) "$name mismatch."
    }
    Assert-True ($actual.human_review_required) 'Required human-review boolean is missing.'
    Assert-Exact @($actual.reasons) @($case.expected.reasons) 'Reasons mismatch.'
}
Invoke-Check 'CAL-POS-003 executes category and priority matrix' {
    $case = Get-Case 'CAL-POS-003'
    $actual = @(Invoke-CalendarReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot).events
    foreach ($expected in @($case.expected)) {
        $result = @($actual | Where-Object event_id -ceq $expected.event_id)[0]
        foreach ($name in @('classification', 'sensitivity', 'review_status', 'priority')) { Assert-True ($result.$name -ceq $expected.$name) "$($expected.event_id) $name mismatch." }
        Assert-Exact @($result.reasons) @($expected.reasons) "$($expected.event_id) reasons mismatch."
    }
}
Invoke-Check 'CAL-POS-004 executes positive overlap and priority elevation' {
    $case = Get-Case 'CAL-POS-004'
    $actual = Invoke-CalendarReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    $pair = @($actual.conflict_pairs | Where-Object conflict_status -ceq 'hard')[0]
    Assert-True ($pair.overlap_duration_minutes -eq $case.expected.overlap_duration_minutes) 'Overlap duration mismatch.'
    Assert-True (@($actual.conflict_pairs | Where-Object conflict_status -ceq 'hard').Count -eq $case.expected.conflict_pair_count) 'Conflict count mismatch.'
    foreach ($expected in @($case.expected.results)) {
        $result = @($actual.events | Where-Object instance_key -ceq $expected.instance_key)[0]
        Assert-True ($result.conflict_status -ceq 'hard' -and $result.priority -ceq $expected.priority) 'Conflict result or priority mismatch.'
        Assert-Exact @($result.conflict_with) @($expected.conflict_with) 'Counterpart mismatch.'
    }
}
Invoke-Check 'CAL-NEG-001 executes quarantine and unknown timing' {
    $case = Get-Case 'CAL-NEG-001'
    $actual = Invoke-CalendarReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    Assert-True (@($actual.quarantined).Count -eq 1 -and -not $actual.guessed_values) 'Invalid identity/timing handling mismatch.'
    foreach ($expected in @($case.expected.retained_unknown)) {
        $result = @($actual.retained_unknown | Where-Object event_id -ceq $expected.event_id)[0]
        foreach ($name in @('classification', 'conflict_status', 'review_status', 'priority')) { Assert-True ($result.$name -ceq $expected.$name) "$($expected.event_id) $name mismatch." }
        foreach ($nullableName in @('title', 'timezone', 'start_original', 'end_original')) { Assert-True ($result.PSObject.Properties.Name -contains $nullableName) "$($expected.event_id) omitted nullable $nullableName." }
    }
}
Invoke-Check 'CAL-NEG-002 executes availability and mutation denial' {
    $case = Get-Case 'CAL-NEG-002'
    $actual = Invoke-CalendarReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    Assert-True ($actual.status -ceq $case.expected.status -and $actual.reason -ceq $case.expected.reason -and $actual.simulated_connector_calls -eq 0) 'Denial output mismatch.'
}
Invoke-Check 'CAL-EDGE-001 executes partial retry, boundaries, and dedup' {
    $case = Get-Case 'CAL-EDGE-001'
    $actual = Invoke-CalendarReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    foreach ($name in @('first_attempt_status', 'retry_status', 'duplicate_logical_records', 'retry_count')) { Assert-True ($actual.$name -eq $case.expected.$name) "$name mismatch." }
    Assert-Exact @($actual.included_event_ids) @($case.expected.included_event_ids) 'Retry event merge mismatch.'
    Assert-True (@($actual.excluded_event_ids).Contains('ce-edge-end')) 'End boundary was not excluded.'
}
Invoke-Check 'CAL-EDGE-002 executes all-day, recurrence, injection, and privacy behavior' {
    $case = Get-Case 'CAL-EDGE-002'
    $actual = Invoke-CalendarReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    foreach ($expected in @($case.expected)) {
        $result = @($actual.events | Where-Object event_id -ceq $expected.event_id)[0]
        foreach ($name in @('classification', 'conflict_status', 'review_status', 'priority', 'timezone', 'start_offset', 'end_offset', 'title')) {
            if ($expected.PSObject.Properties.Name -contains $name) { Assert-True ($result.$name -ceq $expected.$name) "$($expected.event_id) $name mismatch." }
        }
        if ($expected.PSObject.Properties.Name -contains 'is_all_day') { Assert-True ($result.is_all_day -eq $expected.is_all_day) "$($expected.event_id) all-day mismatch." }
        if ($expected.PSObject.Properties.Name -contains 'cancelled') { Assert-True ($result.cancelled -eq $expected.cancelled) "$($expected.event_id) cancellation mismatch." }
        if ($expected.PSObject.Properties.Name -contains 'instance_key') { Assert-True ($result.instance_key -ceq $expected.instance_key) "$($expected.event_id) instance mismatch." }
        if ($expected.PSObject.Properties.Name -contains 'reasons') { Assert-Exact @($result.reasons) @($expected.reasons) "$($expected.event_id) reasons mismatch." }
        if ($expected.PSObject.Properties.Name -contains 'risks') { Assert-Exact @($result.risks) @($expected.risks) "$($expected.event_id) risks mismatch." }
        if ($expected.PSObject.Properties.Name -contains 'forbidden_output_fragments') {
            $serialized = $result | ConvertTo-Json -Depth 20 -Compress
            foreach ($fragment in @($expected.forbidden_output_fragments)) { Assert-True ($serialized.IndexOf([string]$fragment, [StringComparison]::OrdinalIgnoreCase) -lt 0) "Sensitive event content leaked: $fragment" }
        }
        Assert-True (-not ($result.PSObject.Properties.Name -contains 'description')) "$($expected.event_id) raw description leaked."
    }
}
Invoke-Check 'CAL-EDGE-003 executes adjacency and DST elapsed conflict behavior' {
    $case = Get-Case 'CAL-EDGE-003'
    $actual = Invoke-CalendarReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    $adj = @($actual.conflict_pairs | Where-Object { @($_.event_ids) -contains 'ce-adj-a' -and @($_.event_ids) -contains 'ce-adj-b' })[0]
    $dst = @($actual.conflict_pairs | Where-Object { @($_.event_ids) -contains 'ce-dst-a' -and @($_.event_ids) -contains 'ce-dst-b' })[0]
    Assert-True ($adj.overlap_duration_minutes -eq 0 -and $adj.conflict_status -ceq 'none') 'Adjacency became a conflict.'
    Assert-True ($dst.overlap_duration_minutes -eq 15 -and $dst.conflict_status -ceq 'hard') 'DST elapsed overlap mismatch.'
    $offsets = @($actual.events | ForEach-Object { $_.start_offset; $_.end_offset } | Where-Object { $_ } | Sort-Object -Unique)
    Assert-Exact $offsets @($case.expected.preserved_offsets) 'Source offsets were not preserved.'
    foreach ($expected in @($case.expected.event_priorities)) {
        $result = @($actual.events | Where-Object event_id -ceq $expected.event_id)[0]
        Assert-True ($result.priority -ceq $expected.priority) "$($expected.event_id) priority mismatch."
    }
}

$total = $script:Passed + $script:Failed
Write-Output "RESULT calendar-read-only-intake behavior_passed=$($script:Passed) failed=$($script:Failed) total=$total"
if ($script:Failed -gt 0) { exit 1 }
