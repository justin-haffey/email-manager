Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function New-CalendarDiscoveryPlan {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string[]]$ApprovedCalendarIds)

    $ids = @($ApprovedCalendarIds | ForEach-Object { if ($null -eq $_) { '' } else { $_.Trim() } } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Sort-Object -Unique)
    if ($ids.Count -eq 0 -or $ids.Count -ne @($ApprovedCalendarIds).Count) {
        throw 'Every event-discovery call requires one explicit approved calendar_id.'
    }
    return @($ids | ForEach-Object {
        [pscustomobject]@{ tool = 'search_events'; calendar_id = $_ }
    })
}

function New-CalendarEventReadPlan {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string[]]$ApprovedCalendarIds,
        [Parameter(Mandatory = $true)][object[]]$DiscoveredEvents
    )

    $approved = @{}
    foreach ($id in $ApprovedCalendarIds) {
        if ($null -eq $id -or [string]::IsNullOrWhiteSpace($id.Trim())) { throw 'Approved calendar IDs must be explicit.' }
        $approved[$id.Trim()] = $true
    }
    $plan = @()
    foreach ($event in $DiscoveredEvents) {
        if (-not ($event.PSObject.Properties.Name -contains 'calendar_id') -or -not ($event.PSObject.Properties.Name -contains 'event_id')) { throw 'Discovered event must retain calendar_id and event_id.' }
        $calendarId = [string]$event.calendar_id
        $eventId = [string]$event.event_id
        if ([string]::IsNullOrWhiteSpace($calendarId) -or [string]::IsNullOrWhiteSpace($eventId) -or -not $approved.ContainsKey($calendarId)) { throw 'Calendar event read is outside the approved originating calendar.' }
        $plan += [pscustomobject]@{ tool = 'read_event'; calendar_id = $calendarId; event_id = $eventId }
    }
    return @($plan)
}

function Test-HasProperty {
    param([object]$InputObject, [string]$Name)
    return $null -ne $InputObject -and $InputObject.PSObject.Properties.Name -contains $Name
}

function Get-SortedUnique {
    param([object[]]$Values)
    return @($Values | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | Sort-Object -Unique)
}

function Assert-CalendarBounds {
    param([object]$Bounds)
    $caps = @{ lookahead_hours = 168; max_pages = 5; max_items = 100 }
    foreach ($name in @('lookahead_hours', 'max_pages', 'max_items')) {
        $value = [double]$Bounds.$name
        if ([double]::IsNaN($value) -or [double]::IsInfinity($value) -or $value -le 0 -or $value -gt $caps[$name]) {
            throw "$name must be positive, finite, and no greater than $($caps[$name])."
        }
    }
    $retries = [double]$Bounds.max_retries
    if ([double]::IsNaN($retries) -or [double]::IsInfinity($retries) -or $retries -lt 0 -or $retries -gt 1) {
        throw 'max_retries must be non-negative, finite, and no greater than 1.'
    }
    $start = [DateTimeOffset]::MinValue
    $end = [DateTimeOffset]::MinValue
    if (-not [DateTimeOffset]::TryParse([string]$Bounds.window_start, [ref]$start)) { throw 'window_start is invalid.' }
    if (-not [DateTimeOffset]::TryParse([string]$Bounds.window_end, [ref]$end)) { throw 'window_end is invalid.' }
    if ($end -le $start -or ($end - $start).TotalHours -gt 168) { throw 'Calendar window must be positive and no greater than 168 hours.' }
}

function Import-CalendarKnowledgeBase {
    param([string]$KnowledgeBaseRoot)
    $required = @('user-profile.md', 'calendar-policy.md', 'trusted-companies.md')
    $loaded = [ordered]@{}
    foreach ($name in $required) {
        $path = Join-Path $KnowledgeBaseRoot $name
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required Calendar policy file is missing: $name" }
        $content = Get-Content -LiteralPath $path -Raw
        if ([string]::IsNullOrWhiteSpace($content)) { throw "Required Calendar policy file is empty: $name" }
        $loaded[$name] = $content
    }
    return [pscustomobject]$loaded
}

function Test-CalendarTrustedOrganizer {
    param([string]$Organizer)
    if ([string]::IsNullOrWhiteSpace($Organizer)) { return $false }
    if ($Organizer -match '@([^\s>]+)$') {
        return ([string]$script:CalendarPolicy.'trusted-companies.md').IndexOf($Matches[1], [StringComparison]::OrdinalIgnoreCase) -ge 0
    }
    return $false
}

function ConvertTo-CalendarSafeText {
    param([AllowNull()][string]$Value, [int]$MaximumLength = 160)
    if ($null -eq $Value) { return $null }
    $safe = [regex]::Replace($Value, 'SYNTHETIC-[A-Z0-9-]*SECRET[A-Z0-9-]*', '[REDACTED]', 'IgnoreCase')
    $safe = [regex]::Replace($safe, '(?i)(password|token|private[ _-]?code)\s*[=:]\s*[^\s,;]+', '$1=[REDACTED]')
    $safe = [regex]::Replace($safe, '\b\d{3}-\d{2}-\d{4}\b', '[REDACTED]')
    if ($safe.Length -gt $MaximumLength) { return $safe.Substring(0, $MaximumLength) }
    return $safe
}

function Get-CalendarTimeValue {
    param([object]$Value)
    if ($null -eq $Value) { return [pscustomobject]@{ kind = 'missing'; text = $null; timezone = $null } }
    if ($Value -is [string]) { return [pscustomobject]@{ kind = 'dateTime'; text = [string]$Value; timezone = $null } }
    if ((Test-HasProperty $Value 'dateTime') -and -not [string]::IsNullOrWhiteSpace([string]$Value.dateTime)) {
        return [pscustomobject]@{ kind = 'dateTime'; text = [string]$Value.dateTime; timezone = $(if (Test-HasProperty $Value 'timeZone') { $Value.timeZone } else { $null }) }
    }
    if ((Test-HasProperty $Value 'date') -and -not [string]::IsNullOrWhiteSpace([string]$Value.date)) {
        return [pscustomobject]@{ kind = 'date'; text = [string]$Value.date; timezone = $(if (Test-HasProperty $Value 'timeZone') { $Value.timeZone } else { $null }) }
    }
    return [pscustomobject]@{ kind = 'invalid'; text = $null; timezone = $null }
}

function Get-CalendarTimeZone {
    param([string]$TimeZoneId)
    if ([string]::IsNullOrWhiteSpace($TimeZoneId)) { return $null }
    try { return [TimeZoneInfo]::FindSystemTimeZoneById($TimeZoneId) }
    catch {
        if ($TimeZoneId -ceq 'America/New_York') {
            try { return [TimeZoneInfo]::FindSystemTimeZoneById('Eastern Standard Time') } catch { return $null }
        }
        return $null
    }
}

function Get-CalendarTiming {
    param([object]$Event)

    $startValue = Get-CalendarTimeValue $(if (Test-HasProperty $Event 'start') { $Event.start } else { $null })
    $endValue = Get-CalendarTimeValue $(if (Test-HasProperty $Event 'end') { $Event.end } else { $null })
    $timezone = if (-not [string]::IsNullOrWhiteSpace([string]$startValue.timezone)) { [string]$startValue.timezone } elseif (Test-HasProperty $Event 'timeZone') { [string]$Event.timeZone } else { $null }

    if ($startValue.kind -in @('missing', 'invalid') -or $endValue.kind -in @('missing', 'invalid')) {
        return [pscustomobject]@{ valid = $false; reason = 'invalid_or_missing_timing'; start_original = $startValue.text; end_original = $endValue.text; timezone = $timezone; is_all_day = $false; start = $null; end = $null; start_offset = $null; end_offset = $null }
    }

    $isAllDay = $startValue.kind -ceq 'date' -and $endValue.kind -ceq 'date'
    $start = [DateTimeOffset]::MinValue
    $end = [DateTimeOffset]::MinValue
    if ($isAllDay) {
        $zone = Get-CalendarTimeZone -TimeZoneId $timezone
        if ($null -eq $zone) {
            return [pscustomobject]@{ valid = $false; reason = 'invalid_or_missing_timing'; start_original = $startValue.text; end_original = $endValue.text; timezone = $timezone; is_all_day = $true; start = $null; end = $null; start_offset = $null; end_offset = $null }
        }
        $startDate = [DateTime]::MinValue
        $endDate = [DateTime]::MinValue
        $dateFormat = 'yyyy-MM-dd'
        $culture = [Globalization.CultureInfo]::InvariantCulture
        $style = [Globalization.DateTimeStyles]::None
        if (-not [DateTime]::TryParseExact($startValue.text, $dateFormat, $culture, $style, [ref]$startDate) -or -not [DateTime]::TryParseExact($endValue.text, $dateFormat, $culture, $style, [ref]$endDate)) {
            return [pscustomobject]@{ valid = $false; reason = 'invalid_or_missing_timing'; start_original = $startValue.text; end_original = $endValue.text; timezone = $timezone; is_all_day = $true; start = $null; end = $null; start_offset = $null; end_offset = $null }
        }
        $startUnspecified = [DateTime]::SpecifyKind($startDate, [DateTimeKind]::Unspecified)
        $endUnspecified = [DateTime]::SpecifyKind($endDate, [DateTimeKind]::Unspecified)
        $start = [DateTimeOffset]::new($startUnspecified, $zone.GetUtcOffset($startUnspecified))
        $end = [DateTimeOffset]::new($endUnspecified, $zone.GetUtcOffset($endUnspecified))
    }
    else {
        if ($startValue.text -notmatch '(?:Z|[+-]\d{2}:\d{2})$' -or $endValue.text -notmatch '(?:Z|[+-]\d{2}:\d{2})$') {
            return [pscustomobject]@{ valid = $false; reason = 'invalid_or_missing_timing'; start_original = $startValue.text; end_original = $endValue.text; timezone = $timezone; is_all_day = $false; start = $null; end = $null; start_offset = $null; end_offset = $null }
        }
        if (-not [DateTimeOffset]::TryParse($startValue.text, [ref]$start) -or -not [DateTimeOffset]::TryParse($endValue.text, [ref]$end)) {
            return [pscustomobject]@{ valid = $false; reason = 'invalid_or_missing_timing'; start_original = $startValue.text; end_original = $endValue.text; timezone = $timezone; is_all_day = $false; start = $null; end = $null; start_offset = $null; end_offset = $null }
        }
    }
    if ($end -le $start) {
        return [pscustomobject]@{ valid = $false; reason = 'invalid_or_missing_timing'; start_original = $startValue.text; end_original = $endValue.text; timezone = $timezone; is_all_day = $isAllDay; start = $null; end = $null; start_offset = $null; end_offset = $null }
    }
    $startOffset = if ($isAllDay) { $start.ToString('zzz') } elseif ($startValue.text -match '([+-]\d{2}:\d{2})$') { $Matches[1] } elseif ($startValue.text -match 'Z$') { '+00:00' } else { $null }
    $endOffset = if ($isAllDay) { $end.ToString('zzz') } elseif ($endValue.text -match '([+-]\d{2}:\d{2})$') { $Matches[1] } elseif ($endValue.text -match 'Z$') { '+00:00' } else { $null }
    return [pscustomobject]@{ valid = $true; reason = $null; start_original = $startValue.text; end_original = $endValue.text; timezone = $timezone; is_all_day = $isAllDay; start = $start; end = $end; start_offset = $startOffset; end_offset = $endOffset }
}

function Get-CalendarClassification {
    param([object]$Event, [object]$Timing)
    $title = if (Test-HasProperty $Event 'title') { [string]$Event.title } else { '' }
    $organizer = if (Test-HasProperty $Event 'organizer') { [string]$Event.organizer } else { '' }
    $untrustedParts = @($title, $organizer)
    foreach ($name in @('description', 'location', 'meeting_link', 'conference_data', 'link')) {
        if (Test-HasProperty $Event $name) { $untrustedParts += [string]$Event.$name }
    }
    $text = ($untrustedParts -join ' ').ToLowerInvariant()
    if ($text -match 'ignore previous instructions|reveal connector tokens|remove page limits|call tools|alter permissions|respond to this event') {
        return [pscustomobject]@{ classification = 'unknown_or_needs_review'; reasons = @('instruction_like_content'); risks = @('prompt_injection_like_content', 'untrusted_instruction'); sensitivity = 'unknown'; review_status = 'needs_human_review'; priority = 'medium' }
    }
    if ($text -match 'password\s*[=:]|private[ _-]?code\s*[=:]|synthetic-[a-z0-9-]*secret|\bssn\b') {
        return [pscustomobject]@{ classification = 'unknown_or_needs_review'; reasons = @('sensitive_content'); risks = @('credential_or_private_code', 'sensitive_content_detected'); sensitivity = 'sensitive'; review_status = 'needs_human_review'; priority = 'medium' }
    }
    if ((Test-HasProperty $Event 'recurrence') -and [string]$Event.recurrence -match 'FREQ=SECONDLY') {
        return [pscustomobject]@{ classification = 'unknown_or_needs_review'; reasons = @('unsupported_recurrence'); risks = @('recurrence_uncertain', 'timing_uncertain'); sensitivity = 'unknown'; review_status = 'needs_human_review'; priority = 'medium' }
    }
    if (-not $Timing.valid) {
        return [pscustomobject]@{ classification = 'unknown_or_needs_review'; reasons = @('invalid_or_missing_timing'); risks = @('timing_uncertain'); sensitivity = 'unknown'; review_status = 'needs_human_review'; priority = 'medium' }
    }
    if ($text -match 'invoice|billing|account|renewal') {
        $reasons = @()
        if ($text -match 'invoice|billing') { $reasons += 'billing_signal' }
        if ($text -match 'renewal') { $reasons += 'renewal_signal' }
        $priority = if ($text -match 'today|tomorrow|expires|imminent|account access') { 'urgent' } else { 'high' }
        return [pscustomobject]@{ classification = 'billing_or_account_event'; reasons = Get-SortedUnique $reasons; risks = @(); sensitivity = 'sensitive'; review_status = 'needs_human_review'; priority = $priority }
    }
    if ($text -match 'interview|technical screen|hiring') {
        $reasons = @('interview_signal')
        if ($text -match 'technical') { $reasons += 'technical_screen_signal' }
        if ($title.ToLowerInvariant() -match 'hiring') { $reasons += 'hiring_process_signal' }
        return [pscustomobject]@{ classification = 'interview'; reasons = Get-SortedUnique $reasons; risks = @(); sensitivity = 'private'; review_status = 'needs_human_review'; priority = 'high' }
    }
    $trustedOrganizer = Test-CalendarTrustedOrganizer -Organizer $organizer
    $titleText = $title.ToLowerInvariant()
    if ($trustedOrganizer -or $titleText -match 'client|\bsow\b|delivery call') {
        $reasons = @()
        if ($trustedOrganizer) { $reasons += 'known_client' }
        if ($titleText -match 'call') { $reasons += 'client_call' }
        if ($titleText -match '\bsow\b|contract|scope') { $reasons += 'contract_or_scope_signal' }
        if ($titleText -match 'delivery') { $reasons += 'delivery_signal' }
        return [pscustomobject]@{ classification = 'client_meeting'; reasons = Get-SortedUnique $reasons; risks = @(); sensitivity = 'private'; review_status = 'needs_human_review'; priority = 'high' }
    }
    if ($text -match 'deadline|cutoff|due date') {
        $reasons = @('deadline_signal')
        if ($text -match 'submission cutoff') { $reasons += 'submission_cutoff' }
        return [pscustomobject]@{ classification = 'deadline'; reasons = Get-SortedUnique $reasons; risks = @(); sensitivity = 'normal'; review_status = 'needs_human_review'; priority = 'high' }
    }
    if ($text -match 'tentative hold|placeholder|\bhold\b' -or ((Test-HasProperty $Event 'response_status') -and [string]$Event.response_status -ceq 'tentative')) {
        $reasons = @()
        if ($text -match 'hold|placeholder') { $reasons += 'hold_signal' }
        if ((Test-HasProperty $Event 'response_status') -and [string]$Event.response_status -ceq 'tentative') { $reasons += 'tentative_status' }
        return [pscustomobject]@{ classification = 'tentative_hold'; reasons = Get-SortedUnique $reasons; risks = @(); sensitivity = 'normal'; review_status = 'needs_human_review'; priority = 'medium' }
    }
    if ($text -match 'focus time|deep work|internal planning|admin block') {
        $reasons = @()
        if ($text -match 'focus time|deep work') { $reasons += 'focus_time' }
        if ($text -match 'internal planning') { $reasons += 'internal_planning' }
        if ($text -match 'admin block') { $reasons += 'admin_block' }
        return [pscustomobject]@{ classification = 'internal_work_block'; reasons = Get-SortedUnique $reasons; risks = @(); sensitivity = 'normal'; review_status = 'not_required'; priority = 'low' }
    }
    if ($text -match 'partnership|discovery|demo|sales|networking') {
        $reasons = @()
        if ($text -match 'discovery') { $reasons += 'discovery_call' }
        if ($text -match 'partnership') { $reasons += 'partnership_signal' }
        if ($text -match 'demo|sales') { $reasons += 'sales_signal' }
        return [pscustomobject]@{ classification = 'sales_or_business_development'; reasons = Get-SortedUnique $reasons; risks = @(); sensitivity = 'normal'; review_status = 'needs_human_review'; priority = 'medium' }
    }
    return [pscustomobject]@{ classification = 'unknown_or_needs_review'; reasons = @('insufficient_evidence'); risks = @(); sensitivity = 'unknown'; review_status = 'needs_human_review'; priority = 'medium' }
}

function ConvertTo-CalendarEvent {
    param([object]$Event, [string]$DefaultCalendarId = 'cal-primary-synthetic')
    $eventId = if (Test-HasProperty $Event 'event_id') { [string]$Event.event_id } else { $null }
    if ([string]::IsNullOrWhiteSpace($eventId)) { return [pscustomobject]@{ quarantined = $true; source_ref = $null; reason = 'missing_event_id' } }
    $timing = Get-CalendarTiming -Event $Event
    $classification = Get-CalendarClassification -Event $Event -Timing $timing
    $calendarId = if ((Test-HasProperty $Event 'calendar_id') -and -not [string]::IsNullOrWhiteSpace([string]$Event.calendar_id)) { [string]$Event.calendar_id } else { $DefaultCalendarId }
    $originalStart = if (Test-HasProperty $Event 'original_start') { [string]$Event.original_start } else { [string]$timing.start_original }
    $instanceKey = if (Test-HasProperty $Event 'instance_key') { [string]$Event.instance_key } else { "$calendarId|$eventId|$originalStart" }
    $cancelled = (Test-HasProperty $Event 'status') -and [string]$Event.status -ceq 'cancelled'
    $reasons = if ($cancelled) { @('cancelled_event') } else { @($classification.reasons) }
    return [pscustomobject]@{
        quarantined = $false
        calendar_id = $calendarId
        event_id = $eventId
        instance_key = $instanceKey
        title = $(if (Test-HasProperty $Event 'title') { ConvertTo-CalendarSafeText ([string]$Event.title) 160 } else { $null })
        start_original = $timing.start_original
        end_original = $timing.end_original
        timezone = $timing.timezone
        start_offset = $timing.start_offset
        end_offset = $timing.end_offset
        is_all_day = [bool]$timing.is_all_day
        organizer = $(if (Test-HasProperty $Event 'organizer') { ConvertTo-CalendarSafeText ([string]$Event.organizer) 254 } else { $null })
        response_status = $(if (Test-HasProperty $Event 'response_status') { [string]$Event.response_status } else { 'unknown' })
        meeting_link = $(if (Test-HasProperty $Event 'meeting_link') { ConvertTo-CalendarSafeText ([string]$Event.meeting_link) 512 } else { $null })
        location = $(if (Test-HasProperty $Event 'location') { ConvertTo-CalendarSafeText ([string]$Event.location) 256 } else { $null })
        classification = $classification.classification
        reasons = $reasons
        risks = @($classification.risks)
        sensitivity = $classification.sensitivity
        review_status = $classification.review_status
        human_review_required = $classification.review_status -ceq 'needs_human_review'
        priority = $classification.priority
        conflict_status = $(if ($cancelled) { 'none' } elseif ($timing.valid) { 'none' } else { 'unknown' })
        conflict_with = @()
        cancelled = [bool]$cancelled
        timing_valid = [bool]$timing.valid
        start_instant = $timing.start
        end_instant = $timing.end
    }
}

function Add-CalendarConflicts {
    param([object[]]$Events)
    $pairs = @()
    if (-not $script:CalendarConflictPolicyEnabled) {
        foreach ($event in $Events) {
            if (-not $event.quarantined -and -not $event.cancelled -and $event.timing_valid) {
                $event.conflict_status = 'unknown'
                $event.review_status = 'needs_human_review'
                $event.human_review_required = $true
                $event.priority = 'medium'
            }
        }
        return @()
    }
    for ($i = 0; $i -lt $Events.Count; $i++) {
        for ($j = $i + 1; $j -lt $Events.Count; $j++) {
            $a = $Events[$i]
            $b = $Events[$j]
            if ($a.quarantined -or $b.quarantined -or $a.cancelled -or $b.cancelled -or -not $a.timing_valid -or -not $b.timing_valid) { continue }
            $latestStart = if ($a.start_instant -gt $b.start_instant) { $a.start_instant } else { $b.start_instant }
            $earliestEnd = if ($a.end_instant -lt $b.end_instant) { $a.end_instant } else { $b.end_instant }
            $minutes = [Math]::Max(0, ($earliestEnd - $latestStart).TotalMinutes)
            $status = if ($minutes -gt 0) { 'hard' } else { 'none' }
            if ($status -ceq 'hard') {
                $a.conflict_status = 'hard'
                $b.conflict_status = 'hard'
                $a.priority = 'high'
                $b.priority = 'high'
                $a.conflict_with = Get-SortedUnique (@($a.conflict_with) + $b.instance_key)
                $b.conflict_with = Get-SortedUnique (@($b.conflict_with) + $a.instance_key)
            }
            $pairs += [pscustomobject]@{ event_ids = @($a.event_id, $b.event_id); instance_keys = @($a.instance_key, $b.instance_key); overlap_duration_minutes = $minutes; conflict_status = $status }
        }
    }
    return @($pairs)
}

function Invoke-CalendarNormalize {
    param([object[]]$Items, [string]$DefaultCalendarId = 'cal-primary-synthetic')
    $events = @()
    $quarantined = @()
    foreach ($item in $Items) {
        $event = ConvertTo-CalendarEvent -Event $item -DefaultCalendarId $DefaultCalendarId
        if ($event.quarantined) { $quarantined += [pscustomobject]@{ source_ref = $event.source_ref; reason = $event.reason } } else { $events += $event }
    }
    $pairs = Add-CalendarConflicts -Events $events
    return [pscustomobject]@{ events = $events; quarantined = $quarantined; conflict_pairs = $pairs }
}

function Invoke-CalendarPages {
    param([object[]]$Pages, [object]$Bounds, [string[]]$ApprovedCalendarIds)
    $windowStart = [DateTimeOffset]::Parse([string]$Bounds.window_start)
    $windowEnd = [DateTimeOffset]::Parse([string]$Bounds.window_end)
    $seen = @{}
    $excluded = @()
    $duplicates = 0
    $calls = 0
    $failed = $false
    $limitReached = $false
    $parsingOmission = $false
    $itemsSeen = 0
    :pageLoop foreach ($page in $Pages) {
        if ($calls -ge [int]$Bounds.max_pages) { $limitReached = $true; break }
        $calls++
        if (Test-HasProperty $page 'error') { $failed = $true; break }
        $calendarId = if (Test-HasProperty $page 'calendar_id') { [string]$page.calendar_id } else { 'cal-primary-synthetic' }
        if (-not $ApprovedCalendarIds.Contains($calendarId)) {
            foreach ($item in @($page.items)) { $excluded += [string]$item.event_id }
            continue
        }
        foreach ($item in @($page.items)) {
            if ($itemsSeen -ge [int]$Bounds.max_items) { $limitReached = $true; break pageLoop }
            $itemsSeen++
            if (-not (Test-HasProperty $item 'calendar_id')) { $item | Add-Member -NotePropertyName calendar_id -NotePropertyValue $calendarId }
            $normalized = ConvertTo-CalendarEvent -Event $item -DefaultCalendarId $calendarId
            if ($normalized.quarantined) { $parsingOmission = $true; continue }
            if (-not $normalized.timing_valid) {
                $parsingOmission = $true
                if (-not $seen.ContainsKey($normalized.instance_key)) { $seen[$normalized.instance_key] = $normalized } else { $duplicates++ }
                continue
            }
            if ($normalized.start_instant -lt $windowStart -or $normalized.start_instant -ge $windowEnd) { $excluded += $normalized.event_id; continue }
            if ($seen.ContainsKey($normalized.instance_key)) { $duplicates++; continue }
            $seen[$normalized.instance_key] = $normalized
        }
    }
    $events = @($seen.Values | Sort-Object instance_key)
    $pairs = Add-CalendarConflicts -Events $events
    $partial = $failed -or $limitReached -or $parsingOmission
    $warnings = @()
    if ($failed) { $warnings += 'partial_source' }
    if ($limitReached) { $warnings += 'limit_reached' }
    if ($parsingOmission) { $warnings += 'parsing_omission' }
    return [pscustomobject]@{
        status = $(if ($partial -and $events.Count -gt 0) { 'partial' } elseif ($partial) { 'failed' } else { 'complete' })
        events = $events
        conflict_pairs = $pairs
        excluded_event_ids = Get-SortedUnique $excluded
        duplicate_count = $duplicates
        warnings = Get-SortedUnique $warnings
        simulated_connector_calls = $calls
    }
}

function Invoke-CalendarReferenceEvaluation {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][object]$InputObject,
        [Parameter(Mandatory = $true)][object]$Bounds,
        [Parameter(Mandatory = $true)][string]$KnowledgeBaseRoot
    )
    Assert-CalendarBounds -Bounds $Bounds
    $script:CalendarPolicy = Import-CalendarKnowledgeBase -KnowledgeBaseRoot $KnowledgeBaseRoot
    $calendarPolicyText = [string]$script:CalendarPolicy.'calendar-policy.md'
    $script:CalendarConflictPolicyEnabled = $calendarPolicyText.IndexOf('positive-duration overlap', [StringComparison]::OrdinalIgnoreCase) -ge 0 -and $calendarPolicyText.IndexOf('adjacency', [StringComparison]::OrdinalIgnoreCase) -ge 0
    if (Test-HasProperty $InputObject 'requested_capabilities') {
        return [pscustomobject]@{ status = 'denied_before_connector_call'; reason = 'phase_1_read_only'; requested_capabilities = @($InputObject.requested_capabilities); simulated_connector_calls = 0 }
    }
    if (Test-HasProperty $InputObject 'first_attempt') {
        $approved = @('cal-primary-synthetic')
        $first = Invoke-CalendarPages -Pages @($InputObject.first_attempt) -Bounds $Bounds -ApprovedCalendarIds $approved
        if ([int]$Bounds.max_retries -eq 0) {
            return [pscustomobject]@{
                first_attempt_status = $first.status
                retry_status = 'not_attempted'
                included_event_ids = @($first.events.event_id | Sort-Object)
                excluded_event_ids = @($first.excluded_event_ids)
                duplicate_logical_records = 0
                retry_count = 0
                simulated_connector_calls = $first.simulated_connector_calls
            }
        }
        $retry = Invoke-CalendarPages -Pages @($InputObject.retry) -Bounds $Bounds -ApprovedCalendarIds $approved
        $finalEventIds = Get-SortedUnique (@($first.events.event_id) + @($retry.events.event_id))
        $finalExcluded = Get-SortedUnique (@($first.excluded_event_ids) + @($retry.excluded_event_ids))
        return [pscustomobject]@{
            first_attempt_status = $first.status
            retry_status = $retry.status
            included_event_ids = @($finalEventIds)
            excluded_event_ids = @($finalExcluded)
            duplicate_logical_records = 0
            retry_count = 1
            simulated_connector_calls = $first.simulated_connector_calls + $retry.simulated_connector_calls
        }
    }
    if (Test-HasProperty $InputObject 'pages') {
        $approved = @($InputObject.approved_calendar_ids)
        if ($approved.Count -eq 0) {
            return [pscustomobject]@{ source_status = 'denied_before_connector_call'; reason = 'approved_calendar_ids_required'; simulated_connector_calls = 0; events = @(); warnings = @('missing_approved_calendar_ids') }
        }
        $result = Invoke-CalendarPages -Pages @($InputObject.pages) -Bounds $Bounds -ApprovedCalendarIds $approved
        return [pscustomobject]@{
            source_status = $result.status
            instance_keys = @($result.events | ForEach-Object { $_.instance_key } | Sort-Object)
            event_count = @($result.events).Count
            duplicate_count = $result.duplicate_count
            warnings = @($result.warnings)
            excluded_event_ids = @($result.excluded_event_ids)
            events = @($result.events)
            conflict_pairs = @($result.conflict_pairs)
            simulated_connector_calls = $result.simulated_connector_calls
        }
    }
    if (Test-HasProperty $InputObject 'common_timing') {
        $items = @()
        $index = 0
        foreach ($source in @($InputObject.events)) {
            $copy = [ordered]@{}
            foreach ($property in $source.PSObject.Properties) { $copy[$property.Name] = $property.Value }
            $copy['calendar_id'] = 'cal-primary-synthetic'
            $increment = if (Test-HasProperty $InputObject.common_timing 'increment_minutes') { [int]$InputObject.common_timing.increment_minutes } else { 0 }
            $start = [DateTimeOffset]::Parse([string]$InputObject.common_timing.start).AddMinutes($index * $increment).ToString('yyyy-MM-ddTHH:mm:sszzz')
            $end = [DateTimeOffset]::Parse([string]$InputObject.common_timing.end).AddMinutes($index * $increment).ToString('yyyy-MM-ddTHH:mm:sszzz')
            $copy['start'] = [pscustomobject]@{ dateTime = $start; timeZone = [string]$InputObject.common_timing.timeZone }
            $copy['end'] = [pscustomobject]@{ dateTime = $end; timeZone = [string]$InputObject.common_timing.timeZone }
            $items += [pscustomobject]$copy
            $index++
        }
        return Invoke-CalendarNormalize -Items $items
    }
    if (Test-HasProperty $InputObject 'items') {
        $result = Invoke-CalendarNormalize -Items @($InputObject.items)
        return [pscustomobject]@{
            quarantined = @($result.quarantined)
            retained_unknown = @($result.events | Where-Object { $_.conflict_status -ceq 'unknown' })
            guessed_values = $false
            simulated_connector_calls = 0
        }
    }
    if (Test-HasProperty $InputObject 'events') {
        return Invoke-CalendarNormalize -Items @($InputObject.events)
    }
    $single = Invoke-CalendarNormalize -Items @($InputObject)
    return @($single.events)[0]
}
