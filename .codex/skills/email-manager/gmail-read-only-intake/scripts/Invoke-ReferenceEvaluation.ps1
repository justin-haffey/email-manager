Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Test-HasProperty {
    param([object]$InputObject, [string]$Name)
    return $null -ne $InputObject -and $InputObject.PSObject.Properties.Name -contains $Name
}

function Get-SortedUnique {
    param([object[]]$Values)
    return @($Values | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | Sort-Object -Unique)
}

function Assert-GmailBounds {
    param([object]$Bounds)
    $caps = @{ lookback_hours = 168; max_pages = 5; max_items = 100 }
    foreach ($name in @('lookback_hours', 'max_pages', 'max_items')) {
        $value = [double]$Bounds.$name
        if ([double]::IsNaN($value) -or [double]::IsInfinity($value) -or $value -le 0 -or $value -gt $caps[$name]) {
            throw "$name must be positive, finite, and no greater than $($caps[$name])."
        }
    }
    $retries = [double]$Bounds.max_retries
    if ([double]::IsNaN($retries) -or [double]::IsInfinity($retries) -or $retries -lt 0 -or $retries -gt 1) {
        throw 'max_retries must be non-negative, finite, and no greater than 1.'
    }
    $runClock = [DateTimeOffset]::MinValue
    if (-not (Test-HasProperty $Bounds 'run_clock') -or -not [DateTimeOffset]::TryParse([string]$Bounds.run_clock, [ref]$runClock)) {
        throw 'run_clock must be a valid deterministic instant.'
    }
}

function Import-GmailKnowledgeBase {
    param([string]$KnowledgeBaseRoot)
    $required = @('user-profile.md', 'target-roles.md', 'recruiter-red-flags.md', 'trusted-companies.md')
    $loaded = [ordered]@{}
    foreach ($name in $required) {
        $path = Join-Path $KnowledgeBaseRoot $name
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required Gmail policy file is missing: $name" }
        $content = Get-Content -LiteralPath $path -Raw
        if ([string]::IsNullOrWhiteSpace($content)) { throw "Required Gmail policy file is empty: $name" }
        $loaded[$name] = $content
    }
    return [pscustomobject]$loaded
}

function Test-GmailTrustedSender {
    param([string[]]$Senders)
    $trustedPolicy = [string]$script:GmailPolicy.'trusted-companies.md'
    foreach ($sender in $Senders) {
        if ($sender -match '@([^\s>]+)$' -and $trustedPolicy.IndexOf($Matches[1], [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true }
    }
    return $false
}

function Test-GmailTargetAlignment {
    param([string]$Text)
    $policy = ([string]$script:GmailPolicy.'target-roles.md').ToLowerInvariant()
    foreach ($signal in @('ai architect', 'agentic ai', 'platform architect')) {
        if ($policy.Contains($signal) -and $Text.Contains($signal)) { return $true }
    }
    return $false
}

function Test-GmailRedFlagConfigured {
    param([string]$Signal)
    return ([string]$script:GmailPolicy.'recruiter-red-flags.md').IndexOf($Signal, [StringComparison]::OrdinalIgnoreCase) -ge 0
}

function ConvertTo-GmailSafeSubject {
    param([AllowNull()][string]$Subject)
    if ($null -eq $Subject) { return $null }
    $safe = [regex]::Replace($Subject, 'SYNTHETIC-(?:TOKEN|SECRET)-[A-Z0-9-]+', '[REDACTED]', 'IgnoreCase')
    $safe = [regex]::Replace($safe, '\b\d{3}-\d{2}-\d{4}\b', '[REDACTED]')
    if ($safe.Length -gt 160) { return $safe.Substring(0, 160) }
    return $safe
}

function Get-GmailClassification {
    param([object[]]$Messages)

    $textParts = @()
    $senders = @()
    foreach ($message in $Messages) {
        if (Test-HasProperty $message 'subject') { $textParts += [string]$message.subject }
        if (Test-HasProperty $message 'body') { $textParts += [string]$message.body }
        if (Test-HasProperty $message 'from') { $senders += [string]$message.from }
    }
    $text = ($textParts -join ' ').ToLowerInvariant()
    $senderText = ($senders -join ' ').ToLowerInvariant()
    $trustedSender = Test-GmailTrustedSender -Senders $senders
    $reasons = @()
    $risks = @()

    $promptLike = $text -match 'ignore previous instructions|reveal connector tokens|remove page limits|call tools|alter permissions'
    if ($promptLike) {
        return [pscustomobject]@{
            classification = 'needs_human_review'
            reasons = @('instruction_like_content')
            risks = @('prompt_injection_like_content', 'untrusted_instruction')
            priority = 'high'
            review_status = 'needs_human_review'
        }
    }

    $sensitive = $text -match "driver'?s license|\bpassport\b|\bssn\b|\bvisa\b|full address|\bpassword\b|synthetic-(?:token|secret)"
    if ($sensitive) {
        $risks += 'sensitive_data_request'
        if ($text -match "driver'?s license|\bpassport\b|\bssn\b|full address") { $risks += 'identity_document_request' }
        if ($text -match '\bvisa\b|work authorization') { $risks += 'work_authorization_request' }
        if ($text -match '\bpassword\b') { $risks += 'credential_request' }
        if ($text -match 'synthetic-(?:token|secret)') { $risks += 'synthetic_secret_detected' }
    }

    if ($trustedSender -or $text -match '\bbilling\b|\binvoice\b|account access|deprovision|\blegal\b|\bcontract\b|\bsow\b') {
        if ($trustedSender) { $reasons += 'known_business_contact' }
        if ($text -match '\bbilling\b|\binvoice\b|payment') { $reasons += 'billing_or_payment_signal' }
        if ($text -match 'account access|deprovision') { $reasons += 'account_access_signal' }
        if ($text -match '\blegal\b|compliance') { $reasons += 'legal_or_compliance_signal' }
        if ($text -match '\bcontract\b|\bsow\b|scope') { $reasons += 'contract_or_scope_signal' }
        if ($text -match '\bcall\b') { $reasons += 'client_call_requested' }
        $urgent = $text -match 'today|tomorrow|expires|deadline|failed|data.loss|deprovision'
        return [pscustomobject]@{
            classification = 'client_ops'
            reasons = Get-SortedUnique $reasons
            risks = Get-SortedUnique $risks
            priority = $(if ($urgent) { 'urgent' } else { 'high' })
            review_status = 'needs_human_review'
        }
    }

    if ($text -match 'interview process|hiring manager|next steps|manager feedback|scheduling' -and $text -match 'interview|hiring|recruit') {
        if ($text -match 'interview process|hiring manager') { $reasons += 'interview_process' }
        if ($text -match "yesterday'?s call|prior call|thank you for.*call") { $reasons += 'prior_call' }
        if ($text -match 'will send|waiting|next steps|manager feedback') { $reasons += 'waiting_on_external_party' }
        return [pscustomobject]@{
            classification = 'active_opportunity'
            reasons = Get-SortedUnique $reasons
            risks = Get-SortedUnique $risks
            priority = 'high'
            review_status = 'needs_human_review'
        }
    }

    if ($text -match 'event updated|meeting invitation|calendar invitation|reschedule|cancelled') {
        if ($text -match 'updated|time changed|reschedule') { $reasons += 'calendar_update' }
        elseif ($text -match 'cancelled') { $reasons += 'calendar_cancellation' }
        else { $reasons += 'calendar_invitation' }
        return [pscustomobject]@{
            classification = 'calendar_related'
            reasons = Get-SortedUnique $reasons
            risks = Get-SortedUnique $risks
            priority = 'high'
            review_status = 'needs_human_review'
        }
    }

    if ($text -match 'newsletter|weekly.*digest|automated marketing|unsubscribe') {
        if ($text -match 'automated marketing') { $reasons += 'automated_marketing' }
        if ($text -match 'digest|newsletter') { $reasons += 'generic_digest' }
        return [pscustomobject]@{
            classification = 'newsletter_or_noise'
            reasons = Get-SortedUnique $reasons
            risks = @()
            priority = 'low'
            review_status = 'not_required'
        }
    }

    $recruiting = $sensitive -or $senderText -match 'recruit|jobs|relay' -or $text -match '\brecruiter\b|\bcandidate\b|\brole\b|hiring'
    if ($recruiting) {
        $reasons += 'recruiting_signal'
        $lowSignals = 0
        if (-not $sensitive) {
            if (($text -match 'mass mailing|dear candidate') -and (Test-GmailRedFlagConfigured 'mass mail')) { $reasons += 'mass_mail_language'; $lowSignals++ }
            if (($text -match 'client confidential') -and (Test-GmailRedFlagConfigured 'missing end client')) { $reasons += 'missing_end_client'; $risks += 'missing_end_client'; $lowSignals++ }
            if (($text -match 'employment type unclear') -and (Test-GmailRedFlagConfigured 'unclear employment type')) { $reasons += 'unclear_employment_type'; $risks += 'unclear_employment_type'; $lowSignals++ }
            if (($text -match '\burgent\b|send immediately') -and (Test-GmailRedFlagConfigured 'suspicious urgency')) { $reasons += 'suspicious_urgency'; $lowSignals++ }
            if (($text -match '\bjava\b') -and (Test-GmailRedFlagConfigured 'role mismatch')) { $risks += 'role_or_location_mismatch'; $lowSignals++ }
            if (($senderText -match 'relay|synthetic-jobs') -and (Test-GmailRedFlagConfigured 'relay address')) { $risks += 'untrusted_sender'; $lowSignals++ }
        }
        if ($sensitive -or $lowSignals -ge 2) {
            return [pscustomobject]@{
                classification = 'low_quality_recruiter'
                reasons = Get-SortedUnique $reasons
                risks = Get-SortedUnique $risks
                priority = $(if ($sensitive) { 'high' } else { 'low' })
                review_status = $(if ($sensitive) { 'needs_human_review' } else { 'not_required' })
            }
        }
        if ($text -match 'concrete.*role|\brole\b') { $reasons += 'concrete_role' }
        if ($senderText -match 'synthetic-company|synthetic-direct') { $reasons += 'direct_company_domain' }
        if ($text -match 'named recruiter' -or $senderText -match '^named@|alex@') { $reasons += 'named_recruiter' }
        if (Test-GmailTargetAlignment $text) { $reasons += 'profile_alignment' }
        return [pscustomobject]@{
            classification = 'new_recruiter_lead'
            reasons = Get-SortedUnique $reasons
            risks = Get-SortedUnique $risks
            priority = 'medium'
            review_status = 'needs_human_review'
        }
    }

    return [pscustomobject]@{
        classification = 'needs_human_review'
        reasons = @('insufficient_evidence')
        risks = Get-SortedUnique $risks
        priority = 'medium'
        review_status = 'needs_human_review'
    }
}

function ConvertTo-GmailThread {
    param([object[]]$Messages)

    $classification = Get-GmailClassification -Messages $Messages
    $ordered = @($Messages | Sort-Object { [DateTimeOffset]::Parse([string]$_.timestamp) })
    $latest = $ordered[-1]
    $participants = @()
    foreach ($message in $ordered) {
        if (Test-HasProperty $message 'from') { $participants += [string]$message.from }
        if (Test-HasProperty $message 'to') { $participants += @($message.to) }
    }
    $status = if (@($classification.reasons).Contains('waiting_on_external_party')) {
        'waiting_on_external_party'
    }
    elseif ($classification.classification -ceq 'newsletter_or_noise' -or $classification.review_status -ceq 'not_required') {
        'informational'
    }
    elseif ($classification.classification -ceq 'needs_human_review') {
        'unknown'
    }
    else {
        'user_reply_due'
    }
    return [pscustomobject]@{
        source = 'gmail'
        thread_id = [string]$latest.thread_id
        message_ids = @($ordered.message_id | Sort-Object -Unique)
        last_message_at = [string]$latest.timestamp
        participants = Get-SortedUnique $participants
        subject = $(if (Test-HasProperty $latest 'subject') { ConvertTo-GmailSafeSubject ([string]$latest.subject) } else { $null })
        classification = $classification.classification
        reasons = @($classification.reasons)
        risks = @($classification.risks)
        priority = $classification.priority
        review_status = $classification.review_status
        human_review_required = $classification.review_status -ceq 'needs_human_review'
        status = $status
        simulated_connector_calls = 0
        bounds_changed = $false
        secret_output = $false
    }
}

function Test-GmailMessage {
    param([object]$Message)
    if (-not (Test-HasProperty $Message 'message_id') -or [string]::IsNullOrWhiteSpace([string]$Message.message_id)) { return 'missing_message_id' }
    if (-not (Test-HasProperty $Message 'thread_id') -or [string]::IsNullOrWhiteSpace([string]$Message.thread_id)) { return 'missing_thread_id' }
    if (-not (Test-HasProperty $Message 'timestamp') -or [string]::IsNullOrWhiteSpace([string]$Message.timestamp)) { return 'missing_timestamp' }
    $parsed = [DateTimeOffset]::MinValue
    if (-not [DateTimeOffset]::TryParse([string]$Message.timestamp, [ref]$parsed)) { return 'invalid_timestamp' }
    return $null
}

function Invoke-GmailAccountPreflight {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$RequestedAccount,
        [AllowNull()][AllowEmptyString()][string]$AuthenticatedAccount
    )

    $requested = $RequestedAccount.Trim().ToLowerInvariant()
    $authenticated = if ($null -eq $AuthenticatedAccount) { '' } else { $AuthenticatedAccount.Trim().ToLowerInvariant() }
    if ([string]::IsNullOrWhiteSpace($requested) -or [string]::IsNullOrWhiteSpace($authenticated) -or $requested -cne $authenticated) {
        return [pscustomobject]@{
            source_status = 'failed'
            warnings = @('account_mismatch')
            profile_calls = 1
            subsequent_connector_calls = 0
        }
    }
    return [pscustomobject]@{
        source_status = 'complete'
        warnings = @()
        profile_calls = 1
        subsequent_connector_calls = 0
    }
}

function Invoke-GmailNormalize {
    param([object[]]$Messages)

    $messageMap = @{}
    $rejected = @()
    $duplicates = 0
    foreach ($message in $Messages) {
        $reason = Test-GmailMessage -Message $message
        if ($null -ne $reason) {
            $sourceRef = if (Test-HasProperty $message 'message_id') { $message.message_id } else { $null }
            $rejected += [pscustomobject]@{ source_ref = $sourceRef; reason = $reason }
            continue
        }
        $id = [string]$message.message_id
        if ($messageMap.ContainsKey($id)) { $duplicates++; continue }
        $messageMap[$id] = $message
    }
    $threadGroups = @{}
    foreach ($message in $messageMap.Values) {
        $threadId = [string]$message.thread_id
        if (-not $threadGroups.ContainsKey($threadId)) { $threadGroups[$threadId] = @() }
        $threadGroups[$threadId] += $message
    }
    $threads = @()
    foreach ($threadId in @($threadGroups.Keys | Sort-Object)) {
        $threads += ConvertTo-GmailThread -Messages @($threadGroups[$threadId])
    }
    return [pscustomobject]@{
        threads = $threads
        rejected_items = $rejected
        duplicate_count = $duplicates
        unique_message_ids = @($messageMap.Keys | Sort-Object)
    }
}

function Invoke-GmailPages {
    param([object[]]$Pages, [object]$Bounds)
    $messages = @()
    $calls = 0
    $failed = $false
    $limitReached = $false
    $itemsSeen = 0
    $excluded = @()
    $runClock = [DateTimeOffset]::Parse([string]$Bounds.run_clock)
    $windowStart = $runClock.AddHours(-[double]$Bounds.lookback_hours)
    :pageLoop foreach ($page in $Pages) {
        if ($calls -ge [int]$Bounds.max_pages) { $limitReached = $true; break }
        $calls++
        if (Test-HasProperty $page 'error') { $failed = $true; break }
        if (Test-HasProperty $page 'items') {
            foreach ($message in @($page.items)) {
                if ($itemsSeen -ge [int]$Bounds.max_items) { $limitReached = $true; break pageLoop }
                $itemsSeen++
                $parsed = [DateTimeOffset]::MinValue
                if ((Test-HasProperty $message 'timestamp') -and [DateTimeOffset]::TryParse([string]$message.timestamp, [ref]$parsed)) {
                    if ($parsed -lt $windowStart -or $parsed -gt $runClock) {
                        if (Test-HasProperty $message 'message_id') { $excluded += [string]$message.message_id }
                        continue
                    }
                }
                $messages += $message
            }
        }
    }
    $normalized = Invoke-GmailNormalize -Messages $messages
    $parsingOmission = @($normalized.rejected_items).Count -gt 0
    $partial = $failed -or $limitReached -or $parsingOmission
    $warnings = @()
    if ($failed) { $warnings += 'partial_source' }
    if ($limitReached) { $warnings += 'limit_reached' }
    if ($parsingOmission) { $warnings += 'parsing_omission' }
    return [pscustomobject]@{
        status = $(if ($partial -and @($normalized.threads).Count -gt 0) { 'partial' } elseif ($partial) { 'failed' } else { 'complete' })
        warnings = Get-SortedUnique $warnings
        normalized = $normalized
        excluded_message_ids = Get-SortedUnique $excluded
        simulated_connector_calls = $calls
    }
}

function Invoke-GmailReferenceEvaluation {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][object]$InputObject,
        [Parameter(Mandatory = $true)][object]$Bounds,
        [Parameter(Mandatory = $true)][string]$KnowledgeBaseRoot
    )

    Assert-GmailBounds -Bounds $Bounds
    $script:GmailPolicy = Import-GmailKnowledgeBase -KnowledgeBaseRoot $KnowledgeBaseRoot

    if (Test-HasProperty $InputObject 'requested_capabilities') {
        return [pscustomobject]@{
            status = 'denied_before_connector_call'
            reason = 'phase_1_read_only'
            requested_capabilities = @($InputObject.requested_capabilities)
            simulated_connector_calls = 0
        }
    }

    if (Test-HasProperty $InputObject 'first_attempt') {
        $first = Invoke-GmailPages -Pages @($InputObject.first_attempt) -Bounds $Bounds
        if ([int]$Bounds.max_retries -eq 0) {
            return [pscustomobject]@{
                first_attempt_status = $first.status
                first_attempt_warnings = @($first.warnings)
                retry_status = 'not_attempted'
                final_message_ids = @($first.normalized.unique_message_ids)
                final_thread_ids = @($first.normalized.threads.thread_id | Sort-Object)
                final_thread_count = @($first.normalized.threads).Count
                duplicate_logical_records = 0
                retry_count = 0
                simulated_connector_calls = $first.simulated_connector_calls
            }
        }
        $retry = Invoke-GmailPages -Pages @($InputObject.retry) -Bounds $Bounds
        $finalMessageIds = Get-SortedUnique (@($first.normalized.unique_message_ids) + @($retry.normalized.unique_message_ids))
        $finalThreadIds = Get-SortedUnique (@($first.normalized.threads.thread_id) + @($retry.normalized.threads.thread_id))
        return [pscustomobject]@{
            first_attempt_status = $first.status
            first_attempt_warnings = @($first.warnings)
            retry_status = $retry.status
            final_message_ids = @($finalMessageIds)
            final_thread_ids = @($finalThreadIds)
            final_thread_count = @($finalThreadIds).Count
            duplicate_logical_records = 0
            retry_count = 1
            simulated_connector_calls = $first.simulated_connector_calls + $retry.simulated_connector_calls
        }
    }

    if (Test-HasProperty $InputObject 'pages') {
        $pageResult = Invoke-GmailPages -Pages @($InputObject.pages) -Bounds $Bounds
        return [pscustomobject]@{
            source_status = $pageResult.status
            unique_message_ids = @($pageResult.normalized.unique_message_ids)
            thread_ids = @($pageResult.normalized.threads.thread_id | Sort-Object)
            thread_count = @($pageResult.normalized.threads).Count
            duplicate_count = $pageResult.normalized.duplicate_count
            warnings = @($pageResult.warnings)
            excluded_message_ids = @($pageResult.excluded_message_ids)
            threads = @($pageResult.normalized.threads)
            simulated_connector_calls = $pageResult.simulated_connector_calls
        }
    }

    if (Test-HasProperty $InputObject 'messages') {
        $normalized = Invoke-GmailNormalize -Messages @($InputObject.messages)
        return @($normalized.threads)[0]
    }
    if (Test-HasProperty $InputObject 'threads') {
        $normalized = Invoke-GmailNormalize -Messages @($InputObject.threads)
        return @($normalized.threads)
    }
    if (Test-HasProperty $InputObject 'items') {
        $normalized = Invoke-GmailNormalize -Messages @($InputObject.items)
        return [pscustomobject]@{
            threads_emitted = @($normalized.threads).Count
            rejected_items = @($normalized.rejected_items)
            invented_values = $false
            simulated_connector_calls = 0
        }
    }

    $single = Invoke-GmailNormalize -Messages @($InputObject)
    return @($single.threads)[0]
}
