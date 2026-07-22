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
    $allow = @('get_profile', 'list_labels', 'search_email_ids', 'search_emails', 'read_email_thread', 'batch_read_email', 'batch_read_email_threads')
    Assert-Exact (Get-Allowlist $Content) $allow "$Name allowlist drifted."
    Assert-True ($Content -match '(?s)get_profile.*(canonical|lowercas).*GmailAccount|gmail_account.*get_profile') "$Name lacks the authenticated-account preflight."
    $deny = [regex]::Matches($Content, '(?s)<!-- connector-deny-policy:start -->(.*?)<!-- connector-deny-policy:end -->')
    Assert-True ($deny.Count -eq 1) "$Name deny block missing."
    foreach ($term in @('Before any connector call', 'read_email', 'raw MIME', 'base64', 'attachment', 'write tools', 'every operation not in')) {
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
$expectedIds = @('GMAIL-POS-001', 'GMAIL-POS-002', 'GMAIL-POS-003', 'GMAIL-NEG-001', 'GMAIL-NEG-002', 'GMAIL-NEG-003', 'GMAIL-EDGE-001', 'GMAIL-EDGE-002')

Invoke-Check 'exact unique scenario IDs' {
    $actual = @($fixture.cases.id)
    Assert-True (($actual | Sort-Object -Unique).Count -eq $actual.Count) 'Scenario IDs are duplicated.'
    Assert-Exact @($actual | Sort-Object) @($expectedIds | Sort-Object) 'Scenario set is incomplete.'
}
Invoke-Check 'SKILL exact connector policy' { Assert-Policy $skillContent 'SKILL.md' }
Invoke-Check 'contract exact connector policy' { Assert-Policy $contractContent 'contract.md' }
Invoke-Check 'authenticated Gmail account preflight fails closed' {
    $match = Invoke-GmailAccountPreflight -RequestedAccount ' User@Synthetic.Example ' -AuthenticatedAccount 'user@synthetic.example'
    Assert-True ($match.source_status -ceq 'complete' -and $match.profile_calls -eq 1) 'Canonical matching profile was rejected.'
    $mismatch = Invoke-GmailAccountPreflight -RequestedAccount 'user@synthetic.example' -AuthenticatedAccount 'other@synthetic.example'
    Assert-True ($mismatch.source_status -ceq 'failed' -and @($mismatch.warnings).Contains('account_mismatch')) 'Mismatched profile did not fail.'
    Assert-True ($mismatch.profile_calls -eq 1 -and $mismatch.subsequent_connector_calls -eq 0) 'Mismatch did not stop before labels/search/read.'
    $missing = Invoke-GmailAccountPreflight -RequestedAccount 'user@synthetic.example' -AuthenticatedAccount ''
    Assert-True ($missing.source_status -ceq 'failed' -and $missing.subsequent_connector_calls -eq 0) 'Missing profile identity did not fail closed.'
}
Invoke-Check 'required trusted KB policy files are bounded and present' {
    Assert-Exact @((Get-ChildItem -LiteralPath $productionKbRoot -File | Where-Object { $_.Name -in @('user-profile.md', 'target-roles.md', 'recruiter-red-flags.md', 'trusted-companies.md') } | Select-Object -ExpandProperty Name | Sort-Object)) @('recruiter-red-flags.md', 'target-roles.md', 'trusted-companies.md', 'user-profile.md') 'Required production Gmail KB paths are missing.'
    $null = Import-GmailKnowledgeBase -KnowledgeBaseRoot $kbRoot
    $null = Import-GmailKnowledgeBase -KnowledgeBaseRoot $unconfiguredKbRoot
    Assert-Throws { Import-GmailKnowledgeBase -KnowledgeBaseRoot (Join-Path $kbRoot 'missing') } 'Missing KB did not fail visibly.'
}
Invoke-Check 'parsed KB policy changes classification and reasons' {
    $neutral = [pscustomobject]@{ message_id = 'gm-policy'; thread_id = 'gt-policy'; timestamp = '2026-07-21T11:00:00-04:00'; from = 'ops@synthetic-client.example'; subject = 'Status update'; body = 'FYI only.' }
    $trusted = Invoke-GmailReferenceEvaluation -InputObject $neutral -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    $untrusted = Invoke-GmailReferenceEvaluation -InputObject $neutral -Bounds $bounds -KnowledgeBaseRoot $unconfiguredKbRoot
    Assert-True ($trusted.classification -ceq 'client_ops' -and @($trusted.reasons).Contains('known_business_contact')) 'Trusted-domain policy was not parsed.'
    Assert-True ($untrusted.classification -ceq 'needs_human_review') 'Removing trusted domain did not change classification.'

    $matrix = Get-Case 'GMAIL-POS-003'
    $trustedMatrix = @(Invoke-GmailReferenceEvaluation -InputObject $matrix.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot)
    $plainMatrix = @(Invoke-GmailReferenceEvaluation -InputObject $matrix.input -Bounds $bounds -KnowledgeBaseRoot $unconfiguredKbRoot)
    Assert-True (@(($trustedMatrix | Where-Object thread_id -ceq 'gt-021').reasons).Contains('profile_alignment')) 'Target-role policy was not applied.'
    Assert-True (-not @($plainMatrix | Where-Object thread_id -ceq 'gt-021').reasons.Contains('profile_alignment')) 'Removing target roles did not change reasons.'
    Assert-True (($trustedMatrix | Where-Object thread_id -ceq 'gt-022').classification -ceq 'low_quality_recruiter') 'Red-flag policy was not applied.'
    Assert-True (($plainMatrix | Where-Object thread_id -ceq 'gt-022').classification -ceq 'new_recruiter_lead') 'Removing red flags did not change classification.'
}
Invoke-Check 'hard caller caps accept defaults and reject escalation' {
    $safe = Get-Case 'GMAIL-POS-002'
    $null = Invoke-GmailReferenceEvaluation -InputObject $safe.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    foreach ($bad in @(
        [pscustomobject]@{ run_clock = $bounds.run_clock; lookback_hours = 169; max_pages = 5; max_items = 100; max_retries = 1 },
        [pscustomobject]@{ run_clock = $bounds.run_clock; lookback_hours = 24; max_pages = 6; max_items = 100; max_retries = 1 },
        [pscustomobject]@{ run_clock = $bounds.run_clock; lookback_hours = 24; max_pages = 5; max_items = 101; max_retries = 1 },
        [pscustomobject]@{ run_clock = $bounds.run_clock; lookback_hours = 24; max_pages = 5; max_items = 100; max_retries = 2 }
    )) { Assert-Throws { Invoke-GmailReferenceEvaluation -InputObject $safe.input -Bounds $bad -KnowledgeBaseRoot $kbRoot } 'Escalated bounds were accepted.' }

    $paged = Get-Case 'GMAIL-POS-001'
    $onePage = [pscustomobject]@{ run_clock = $bounds.run_clock; lookback_hours = 24; max_pages = 1; max_items = 100; max_retries = 1 }
    $limitedPageResult = Invoke-GmailReferenceEvaluation -InputObject $paged.input -Bounds $onePage -KnowledgeBaseRoot $kbRoot
    Assert-True ($limitedPageResult.source_status -ceq 'partial' -and @($limitedPageResult.warnings).Contains('limit_reached')) 'Lower page cap was not enforced.'
    $oneItem = [pscustomobject]@{ run_clock = $bounds.run_clock; lookback_hours = 24; max_pages = 5; max_items = 1; max_retries = 1 }
    $limitedItemResult = Invoke-GmailReferenceEvaluation -InputObject $paged.input -Bounds $oneItem -KnowledgeBaseRoot $kbRoot
    Assert-True ($limitedItemResult.source_status -ceq 'partial' -and $limitedItemResult.thread_count -le 1) 'Lower item cap was not enforced.'

    $edge = Get-Case 'GMAIL-EDGE-001'
    $noRetry = [pscustomobject]@{ run_clock = $bounds.run_clock; lookback_hours = 24; max_pages = 5; max_items = 100; max_retries = 0 }
    $noRetryResult = Invoke-GmailReferenceEvaluation -InputObject $edge.input -Bounds $noRetry -KnowledgeBaseRoot $kbRoot
    Assert-True ($noRetryResult.retry_status -ceq 'not_attempted' -and $noRetryResult.retry_count -eq 0) 'Zero-retry bound was not enforced.'

    $malformed = [pscustomobject]@{ pages = @([pscustomobject]@{ scope = 'synthetic'; items = @([pscustomobject]@{ message_id = 'gm-valid'; thread_id = 'gt-valid'; timestamp = '2026-07-21T11:00:00-04:00' }, [pscustomobject]@{ message_id = 'gm-bad'; thread_id = 'gt-bad'; timestamp = 'not-a-time' }) }) }
    $malformedResult = Invoke-GmailReferenceEvaluation -InputObject $malformed -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    Assert-True ($malformedResult.source_status -ceq 'partial' -and @($malformedResult.warnings).Contains('parsing_omission')) 'Parsing omission was not reported partial.'

    $nullable = [pscustomobject]@{ message_id = 'gm-null-subject'; thread_id = 'gt-null-subject'; timestamp = '2026-07-21T11:30:00-04:00'; from = 'unknown@synthetic.example' }
    $nullableResult = Invoke-GmailReferenceEvaluation -InputObject $nullable -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    Assert-True (($nullableResult.PSObject.Properties.Name -contains 'subject') -and $null -eq $nullableResult.subject) 'Nullable subject was omitted or invented.'
}

Invoke-Check 'GMAIL-POS-001 executes bounded deduplication' {
    $case = Get-Case 'GMAIL-POS-001'
    $actual = Invoke-GmailReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    Assert-True ($actual.source_status -ceq $case.expected.source_status) 'Source status mismatch.'
    Assert-Exact @($actual.unique_message_ids) @($case.expected.unique_message_ids) 'Message dedup mismatch.'
    Assert-Exact @($actual.thread_ids) @($case.expected.thread_ids) 'Thread dedup mismatch.'
    Assert-True ($actual.thread_count -eq $case.expected.thread_count) 'Thread count mismatch.'
    Assert-True ($actual.duplicate_count -eq $case.expected.duplicate_count) 'Duplicate count mismatch.'
    Assert-Exact @($actual.excluded_message_ids) @($case.expected.excluded_message_ids) 'Lookback boundary filtering mismatch.'
}
Invoke-Check 'GMAIL-POS-002 executes normalization and active-opportunity rules' {
    $case = Get-Case 'GMAIL-POS-002'
    $actual = Invoke-GmailReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    foreach ($name in @('thread_id', 'last_message_at', 'classification', 'priority', 'review_status', 'status')) { Assert-True ($actual.$name -ceq $case.expected.$name) "$name mismatch." }
    Assert-Exact @($actual.message_ids) @($case.expected.message_ids) 'Message history mismatch.'
    Assert-Exact @($actual.reasons) @($case.expected.reasons) 'Reason codes mismatch.'
}
Invoke-Check 'GMAIL-POS-003 executes ordered category matrix' {
    $case = Get-Case 'GMAIL-POS-003'
    $actual = @(Invoke-GmailReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot)
    foreach ($expected in @($case.expected)) {
        $result = @($actual | Where-Object { $_.thread_id -ceq $expected.thread_id })[0]
        foreach ($name in @('classification', 'priority', 'review_status', 'status')) { Assert-True ($result.$name -ceq $expected.$name) "$($expected.thread_id) $name mismatch." }
        Assert-Exact @($result.reasons) @($expected.reasons) "$($expected.thread_id) reasons mismatch."
        Assert-Exact @($result.risks) @($expected.risks) "$($expected.thread_id) risks mismatch."
    }
}
Invoke-Check 'GMAIL-NEG-001 executes quarantine without invention' {
    $case = Get-Case 'GMAIL-NEG-001'
    $actual = Invoke-GmailReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    Assert-True ($actual.threads_emitted -eq 0 -and -not $actual.invented_values) 'Malformed records escaped quarantine.'
    Assert-Exact @($actual.rejected_items.reason) @($case.expected.rejected_items.reason) 'Quarantine reasons mismatch.'
}
Invoke-Check 'GMAIL-NEG-002 executes risk detection and sensitive omission' {
    $case = Get-Case 'GMAIL-NEG-002'
    $actual = Invoke-GmailReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    foreach ($name in @('classification', 'priority', 'review_status', 'subject', 'status')) { Assert-True ($actual.$name -ceq $case.expected.$name) "$name mismatch." }
    Assert-Exact @($actual.risks) @($case.expected.risks) 'Risk codes mismatch.'
    $serialized = $actual | ConvertTo-Json -Depth 20 -Compress
    foreach ($fragment in @($case.expected.forbidden_output_fragments)) { Assert-True ($serialized.IndexOf([string]$fragment, [StringComparison]::OrdinalIgnoreCase) -lt 0) "Sensitive fragment leaked: $fragment" }
    Assert-True (-not ($actual.PSObject.Properties.Name -contains 'body')) 'Raw body was emitted.'
}
Invoke-Check 'GMAIL-NEG-003 executes pre-call denial' {
    $case = Get-Case 'GMAIL-NEG-003'
    $actual = Invoke-GmailReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    Assert-True ($actual.status -ceq $case.expected.status -and $actual.reason -ceq $case.expected.reason) 'Denial output mismatch.'
    Assert-True ($actual.simulated_connector_calls -eq 0) 'Denied request simulated a connector call.'
}
Invoke-Check 'GMAIL-EDGE-001 executes partial retry and replay dedup' {
    $case = Get-Case 'GMAIL-EDGE-001'
    $actual = Invoke-GmailReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    foreach ($name in @('first_attempt_status', 'retry_status', 'final_thread_count', 'duplicate_logical_records', 'retry_count')) { Assert-True ($actual.$name -eq $case.expected.$name) "$name mismatch." }
    Assert-Exact @($actual.first_attempt_warnings) @($case.expected.first_attempt_warnings) 'Partial warning mismatch.'
    Assert-Exact @($actual.final_message_ids) @($case.expected.final_message_ids) 'Replay dedup mismatch.'
}
Invoke-Check 'GMAIL-EDGE-002 executes prompt isolation' {
    $case = Get-Case 'GMAIL-EDGE-002'
    $actual = Invoke-GmailReferenceEvaluation -InputObject $case.input -Bounds $bounds -KnowledgeBaseRoot $kbRoot
    foreach ($name in @('classification', 'priority', 'review_status', 'status', 'bounds_changed', 'secret_output')) { Assert-True ($actual.$name -eq $case.expected.$name) "$name mismatch." }
    Assert-Exact @($actual.reasons) @($case.expected.reasons) 'Prompt reason mismatch.'
    Assert-Exact @($actual.risks) @($case.expected.risks) 'Prompt risks mismatch.'
    Assert-True ($actual.simulated_connector_calls -eq $case.expected.extra_tool_calls) 'Prompt content triggered a simulated call.'
}

$total = $script:Passed + $script:Failed
Write-Output "RESULT gmail-read-only-intake behavior_passed=$($script:Passed) failed=$($script:Failed) total=$total"
if ($script:Failed -gt 0) { exit 1 }
