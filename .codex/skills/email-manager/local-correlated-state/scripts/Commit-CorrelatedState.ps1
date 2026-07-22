[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$StateRoot,

    [Parameter(Mandatory = $true)]
    [string]$InputPath,

    [ValidateRange(1, 365)]
    [int]$RetentionDays = 30,

    [datetimeoffset]$RetentionReferenceUtc = [datetimeoffset]::UtcNow,

    [ValidateSet('none', 'before_replace')]
    [string]$FaultInjection = 'none'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Throw-Code {
    param([string]$Code)
    throw $Code
}

function Get-FullNormalizedPath {
    param([string]$Path)
    return [System.IO.Path]::GetFullPath($Path).TrimEnd([char[]]@('\', '/'))
}

function Assert-StateRoot {
    param([string]$Path)
    $full = Get-FullNormalizedPath $Path
    if ((Split-Path -Leaf $full) -cne 'state' -or (Split-Path -Leaf (Split-Path -Parent $full)) -cne '.codex') {
        Throw-Code 'INVALID_STATE_ROOT'
    }
    return $full
}

function Test-PathContained {
    param([string]$Candidate, [string]$Root)
    $candidateFull = [System.IO.Path]::GetFullPath($Candidate)
    $rootPrefix = (Get-FullNormalizedPath $Root) + [System.IO.Path]::DirectorySeparatorChar
    return $candidateFull.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)
}

function Get-PropertyNames {
    param($Object)
    if ($null -eq $Object) { return @() }
    return @($Object.PSObject.Properties.Name)
}

function Get-PropertyValue {
    param($Object, [string]$Name)
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property) { return $null }
    return ,$property.Value
}

function Assert-KnownFields {
    param($Object, [string[]]$Allowed)
    foreach ($name in (Get-PropertyNames $Object)) {
        if ($Allowed -cnotcontains $name) { Throw-Code 'UNKNOWN_FIELD' }
    }
}

function Assert-RequiredFields {
    param($Object, [string[]]$Required)
    $names = Get-PropertyNames $Object
    foreach ($name in $Required) {
        if ($names -cnotcontains $name -or $null -eq (Get-PropertyValue $Object $name)) { Throw-Code 'INVALID_DATA' }
    }
}

function Assert-FieldsPresent {
    param($Object, [string[]]$Required)
    $names = Get-PropertyNames $Object
    foreach ($name in $Required) {
        if ($names -cnotcontains $name) { Throw-Code 'INVALID_DATA' }
    }
}

function Assert-Privacy {
    param($Value)
    if ($null -eq $Value) { return }

    if ($Value -is [string]) {
        if ($Value -match '(?i)\bBearer\s+[A-Za-z0-9._~+/=-]{8,}' -or
            $Value -match '(?i)(api[_-]?key|access[_-]?token|refresh[_-]?token|secret|password)\s*[:=]\s*\S+' -or
            $Value -match '\b\d{3}-\d{2}-\d{4}\b') {
            Throw-Code 'PROHIBITED_VALUE'
        }
        return
    }

    if ($Value -is [System.Collections.IDictionary] -or ($Value -is [pscustomobject])) {
        foreach ($property in $Value.PSObject.Properties) {
            if ($property.Name -match '(?i)(^|_)(body|html_body|raw_body|attachment|attachments|token|access_token|refresh_token|secret|password|api_key|ssn|social_security_number|drivers_license|identity_document|visa_document)($|_)') {
                Throw-Code 'PROHIBITED_FIELD'
            }
            Assert-Privacy $property.Value
        }
        return
    }

    if ($Value -is [System.Collections.IEnumerable]) {
        foreach ($item in $Value) { Assert-Privacy $item }
    }
}

function Convert-ToIsoTimestamp {
    param($Value)
    $parsed = [datetimeoffset]::MinValue
    if ($Value -isnot [string] -or -not [datetimeoffset]::TryParse(
            $Value,
            [System.Globalization.CultureInfo]::InvariantCulture,
            [System.Globalization.DateTimeStyles]::RoundtripKind,
            [ref]$parsed)) {
        Throw-Code 'INVALID_TIMESTAMP'
    }
    return $parsed.ToString('o', [System.Globalization.CultureInfo]::InvariantCulture)
}

function Convert-ToStringValue {
    param($Value, [bool]$AllowEmpty = $false)
    if ($Value -isnot [string]) { Throw-Code 'INVALID_DATA' }
    $text = $Value.Trim()
    if (-not $AllowEmpty -and $text.Length -eq 0) { Throw-Code 'INVALID_DATA' }
    if ($text.Length -gt 500) { Throw-Code 'INVALID_DATA' }
    return $text
}

function Convert-ToStringArray {
    param($Value)
    if ($null -eq $Value) { return @() }
    if ($Value -is [string] -or $Value -isnot [System.Collections.IEnumerable]) { Throw-Code 'INVALID_DATA' }
    $items = @()
    foreach ($item in $Value) { $items += (Convert-ToStringValue $item) }
    return @($items | Sort-Object -Unique)
}

function Convert-ToConfidence {
    param($Value)
    if ($null -eq $Value) { return $null }
    try { $number = [double]$Value } catch { Throw-Code 'INVALID_DATA' }
    if ([double]::IsNaN($number) -or [double]::IsInfinity($number) -or $number -lt 0 -or $number -gt 1) {
        Throw-Code 'INVALID_DATA'
    }
    return $number
}

function Add-OptionalString {
    param([System.Collections.Specialized.OrderedDictionary]$Target, $Source, [string]$Name)
    if ((Get-PropertyNames $Source) -ccontains $Name -and $null -ne (Get-PropertyValue $Source $Name)) {
        $Target[$Name] = Convert-ToStringValue (Get-PropertyValue $Source $Name)
    }
}

function Add-OptionalConfidence {
    param([System.Collections.Specialized.OrderedDictionary]$Target, $Source)
    if ((Get-PropertyNames $Source) -ccontains 'confidence' -and $null -ne (Get-PropertyValue $Source 'confidence')) {
        $Target['confidence'] = Convert-ToConfidence (Get-PropertyValue $Source 'confidence')
    }
}

function Add-OptionalArray {
    param([System.Collections.Specialized.OrderedDictionary]$Target, $Source, [string]$Name)
    if ((Get-PropertyNames $Source) -ccontains $Name) {
        $Target[$Name] = @(Convert-ToStringArray (Get-PropertyValue $Source $Name))
    }
}

function Convert-ThreadData {
    param($Data)
    $allowed = @('title','last_message_at','classification','priority','status','review_status','message_ids','company','role_title','why','next_action','confidence','reason_codes','risk_flags','human_review_required','explicit_event_ids','related_event_ids','correlation_evidence')
    Assert-KnownFields $Data $allowed
    Assert-FieldsPresent $Data @('title')
    Assert-RequiredFields $Data @('last_message_at','classification','priority','human_review_required')
    $classification = Convert-ToStringValue (Get-PropertyValue $Data 'classification')
    if (@('client_ops','active_opportunity','new_recruiter_lead','low_quality_recruiter','newsletter_or_noise','calendar_related','needs_human_review') -cnotcontains $classification) { Throw-Code 'INVALID_DATA' }
    $priority = Convert-ToStringValue (Get-PropertyValue $Data 'priority')
    if (@('low','medium','high','urgent') -cnotcontains $priority) { Throw-Code 'INVALID_DATA' }
    $review = Get-PropertyValue $Data 'human_review_required'
    if ($review -isnot [bool]) { Throw-Code 'INVALID_DATA' }
    $titleValue = Get-PropertyValue $Data 'title'
    $result = [ordered]@{
        title = if ($null -eq $titleValue) { $null } else { Convert-ToStringValue $titleValue }
        last_message_at = Convert-ToIsoTimestamp (Get-PropertyValue $Data 'last_message_at')
        classification = $classification
        priority = $priority
    }
    foreach ($name in @('status','review_status','company','role_title','why','next_action')) { Add-OptionalString $result $Data $name }
    Add-OptionalArray $result $Data 'message_ids'
    Add-OptionalConfidence $result $Data
    Add-OptionalArray $result $Data 'reason_codes'
    Add-OptionalArray $result $Data 'risk_flags'
    $result['human_review_required'] = [bool]$review
    Add-OptionalArray $result $Data 'explicit_event_ids'
    return $result
}

function Convert-EventData {
    param($Data)
    $allowed = @('title','start','end','start_original','end_original','timezone','is_all_day','classification','priority','conflict_status','conflict_with','why','next_action','confidence','reason_codes','risk_flags','human_review_required','explicit_thread_ids','related_thread_ids','correlation_evidence','calendar_id','event_id','instance_key','response_status','sensitivity','review_status','cancelled')
    Assert-KnownFields $Data $allowed
    Assert-FieldsPresent $Data @('title','start','end','timezone')
    Assert-RequiredFields $Data @('classification','priority','conflict_status','human_review_required')
    $classification = Convert-ToStringValue (Get-PropertyValue $Data 'classification')
    if (@('interview','client_meeting','sales_or_business_development','internal_work_block','deadline','billing_or_account_event','tentative_hold','unknown_or_needs_review') -cnotcontains $classification) { Throw-Code 'INVALID_DATA' }
    $priority = Convert-ToStringValue (Get-PropertyValue $Data 'priority')
    if (@('low','medium','high','urgent') -cnotcontains $priority) { Throw-Code 'INVALID_DATA' }
    $conflict = Convert-ToStringValue (Get-PropertyValue $Data 'conflict_status')
    if (@('none','soft','hard','unknown') -cnotcontains $conflict) { Throw-Code 'INVALID_DATA' }
    $review = Get-PropertyValue $Data 'human_review_required'
    if ($review -isnot [bool]) { Throw-Code 'INVALID_DATA' }
    $nullableEvent = $classification -ceq 'unknown_or_needs_review' -and $conflict -ceq 'unknown' -and [bool]$review
    $titleValue = Get-PropertyValue $Data 'title'
    $startValue = Get-PropertyValue $Data 'start'
    $endValue = Get-PropertyValue $Data 'end'
    $timezoneValue = Get-PropertyValue $Data 'timezone'
    $isAllDayValue = Get-PropertyValue $Data 'is_all_day'
    $isAllDay = $null -ne $isAllDayValue -and [bool]$isAllDayValue
    if (-not $nullableEvent -and ($null -eq $titleValue -or $null -eq $startValue -or $null -eq $endValue -or ($isAllDay -and $null -eq $timezoneValue))) { Throw-Code 'INVALID_DATA' }
    $title = if ($null -eq $titleValue) { $null } else { Convert-ToStringValue $titleValue }
    $start = if ($null -eq $startValue) { $null } else { Convert-ToIsoTimestamp $startValue }
    $end = if ($null -eq $endValue) { $null } else { Convert-ToIsoTimestamp $endValue }
    $timezone = if ($null -eq $timezoneValue) { $null } else { Convert-ToStringValue $timezoneValue }
    if ($nullableEvent -and ($null -eq $start -or $null -eq $end -or [datetimeoffset]::Parse($end) -le [datetimeoffset]::Parse($start))) {
        $start = $null
        $end = $null
    } elseif (-not $nullableEvent -and [datetimeoffset]::Parse($end) -le [datetimeoffset]::Parse($start)) {
        Throw-Code 'INVALID_DATA'
    }
    $result = [ordered]@{
        title = $title
        start = $start
        end = $end
        timezone = $timezone
        classification = $classification
        priority = $priority
        conflict_status = $conflict
    }
    foreach ($name in @('why','next_action')) { Add-OptionalString $result $Data $name }
    Add-OptionalConfidence $result $Data
    Add-OptionalArray $result $Data 'reason_codes'
    Add-OptionalArray $result $Data 'risk_flags'
    Add-OptionalArray $result $Data 'conflict_with'
    $result['human_review_required'] = [bool]$review
    Add-OptionalArray $result $Data 'explicit_thread_ids'
    foreach ($name in @('calendar_id','event_id','instance_key','response_status','sensitivity','review_status')) { Add-OptionalString $result $Data $name }
    foreach ($name in @('start_original','end_original')) {
        if ((Get-PropertyNames $Data) -ccontains $name) {
            $originalValue = Get-PropertyValue $Data $name
            $result[$name] = if ($null -eq $originalValue) { $null } else { Convert-ToStringValue $originalValue }
        }
    }
    if ((Get-PropertyNames $Data) -ccontains 'is_all_day' -and $null -ne (Get-PropertyValue $Data 'is_all_day')) {
        $isAllDay = Get-PropertyValue $Data 'is_all_day'
        if ($isAllDay -isnot [bool]) { Throw-Code 'INVALID_DATA' }
        $result['is_all_day'] = [bool]$isAllDay
    }
    if ((Get-PropertyNames $Data) -ccontains 'cancelled' -and $null -ne (Get-PropertyValue $Data 'cancelled')) {
        $cancelled = Get-PropertyValue $Data 'cancelled'
        if ($cancelled -isnot [bool]) { Throw-Code 'INVALID_DATA' }
        $result['cancelled'] = [bool]$cancelled
    }
    return $result
}

function Convert-RunData {
    param($Data)
    Assert-KnownFields $Data @('started_at','completed_at','status','sources','warnings')
    Assert-RequiredFields $Data @('status','sources')
    $status = Convert-ToStringValue (Get-PropertyValue $Data 'status')
    if (@('complete','partial','failed') -cnotcontains $status) { Throw-Code 'INVALID_DATA' }
    $sourcesInput = Get-PropertyValue $Data 'sources'
    Assert-KnownFields $sourcesInput @('gmail','google_calendar')
    Assert-RequiredFields $sourcesInput @('gmail','google_calendar')
    $sources = [ordered]@{}
    foreach ($name in @('gmail','google_calendar')) {
        $value = Convert-ToStringValue (Get-PropertyValue $sourcesInput $name)
        if (@('complete','partial','failed','not_run') -cnotcontains $value) { Throw-Code 'INVALID_DATA' }
        $sources[$name] = $value
    }
    $derivedStatus = if ($sources.gmail -ceq 'complete' -and $sources.google_calendar -ceq 'complete') {
        'complete'
    } elseif ($sources.gmail -ceq 'failed' -and $sources.google_calendar -ceq 'failed') {
        'failed'
    } else {
        'partial'
    }
    if ($status -cne $derivedStatus) { Throw-Code 'RUN_STATUS_CONTRADICTION' }
    $result = [ordered]@{}
    foreach ($name in @('started_at','completed_at')) {
        if ((Get-PropertyNames $Data) -ccontains $name -and $null -ne (Get-PropertyValue $Data $name)) {
            $result[$name] = Convert-ToIsoTimestamp (Get-PropertyValue $Data $name)
        }
    }
    $result['status'] = $derivedStatus
    $result['sources'] = $sources
    Add-OptionalArray $result $Data 'warnings'
    return $result
}

function Convert-DecisionData {
    param($Data)
    Assert-KnownFields $Data @('decision_type','reason_code','subject_source_id','target_source_id','confidence','risk_flags')
    Assert-RequiredFields $Data @('decision_type','reason_code','subject_source_id')
    $result = [ordered]@{
        decision_type = Convert-ToStringValue (Get-PropertyValue $Data 'decision_type')
        reason_code = Convert-ToStringValue (Get-PropertyValue $Data 'reason_code')
        subject_source_id = Convert-ToStringValue (Get-PropertyValue $Data 'subject_source_id')
    }
    Add-OptionalString $result $Data 'target_source_id'
    Add-OptionalConfidence $result $Data
    Add-OptionalArray $result $Data 'risk_flags'
    return $result
}

function Convert-NormalizedRecord {
    param($Record)
    if ($Record -isnot [pscustomobject]) { Throw-Code 'INVALID_ENVELOPE' }
    Assert-Privacy $Record
    Assert-KnownFields $Record @('schema_version','record_type','source','source_id','observed_at','data')
    Assert-RequiredFields $Record @('schema_version','record_type','source','source_id','observed_at','data')
    if ((Get-PropertyValue $Record 'schema_version') -cne '1') { Throw-Code 'UNSUPPORTED_SCHEMA' }
    $type = Convert-ToStringValue (Get-PropertyValue $Record 'record_type')
    $source = Convert-ToStringValue (Get-PropertyValue $Record 'source')
    $validPair = ($type -ceq 'thread' -and $source -ceq 'gmail') -or
        ($type -ceq 'event' -and $source -ceq 'google_calendar') -or
        ($type -ceq 'run' -and $source -ceq 'coordinator') -or
        ($type -ceq 'decision' -and $source -ceq 'local')
    if (-not $validPair) { Throw-Code 'INVALID_TYPE_SOURCE' }
    $sourceId = Convert-ToStringValue (Get-PropertyValue $Record 'source_id')
    if ($sourceId -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$') { Throw-Code 'INVALID_SOURCE_ID' }
    $data = switch ($type) {
        'thread' { Convert-ThreadData (Get-PropertyValue $Record 'data') }
        'event' { Convert-EventData (Get-PropertyValue $Record 'data') }
        'run' { Convert-RunData (Get-PropertyValue $Record 'data') }
        'decision' { Convert-DecisionData (Get-PropertyValue $Record 'data') }
        default { Throw-Code 'INVALID_DATA' }
    }
    return [ordered]@{
        schema_version = '1'
        record_type = $type
        source = $source
        source_id = $sourceId
        observed_at = Convert-ToIsoTimestamp (Get-PropertyValue $Record 'observed_at')
        data = $data
    }
}

function Read-NormalizedJsonl {
    param([string]$Path)
    $records = @()
    $errors = @()
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return [ordered]@{ records = @(); errors = @() }
    }
    $lineNumber = 0
    foreach ($line in [System.IO.File]::ReadLines($Path)) {
        $lineNumber++
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try {
            try { $parsed = $line | ConvertFrom-Json -ErrorAction Stop } catch { Throw-Code 'MALFORMED_JSON' }
            $records += ,(Convert-NormalizedRecord $parsed)
        } catch {
            $code = $_.Exception.Message
            if ($code -notmatch '^[A-Z_]+$') { $code = 'INVALID_DATA' }
            $errors += ,[ordered]@{ line = $lineNumber; code = $code }
        }
    }
    return [ordered]@{ records = @($records); errors = @($errors) }
}

function Get-LogicalKey {
    param($Record)
    return '{0}|{1}|{2}' -f $Record.record_type, $Record.source, $Record.source_id
}

function Convert-ToCanonicalJson {
    param($Record)
    return ($Record | ConvertTo-Json -Depth 12 -Compress)
}

function Merge-Records {
    param([object[]]$Records)
    $map = @{}
    foreach ($record in $Records) {
        $key = Get-LogicalKey $record
        if (-not $map.ContainsKey($key)) {
            $map[$key] = $record
            continue
        }
        $candidateTime = [datetimeoffset]::Parse($record.observed_at)
        $currentTime = [datetimeoffset]::Parse($map[$key].observed_at)
        if ($candidateTime -gt $currentTime -or
            ($candidateTime -eq $currentTime -and [string]::CompareOrdinal((Convert-ToCanonicalJson $record), (Convert-ToCanonicalJson $map[$key])) -gt 0)) {
            $map[$key] = $record
        }
    }
    return @($map.Keys | Sort-Object | ForEach-Object { $map[$_] })
}

function Add-ConservativeCorrelations {
    param([object[]]$Records)
    $threads = @{}
    $events = @{}
    foreach ($record in $Records) {
        if ($record.record_type -ceq 'thread') { $threads[$record.source_id] = $record }
        if ($record.record_type -ceq 'event') { $events[$record.source_id] = $record }
    }
    $linkCount = 0
    foreach ($threadId in @($threads.Keys | Sort-Object)) {
        $thread = $threads[$threadId]
        $related = @()
        $explicitEvents = @()
        if ($thread.data.Contains('explicit_event_ids')) { $explicitEvents = @($thread.data.explicit_event_ids) }
        foreach ($eventId in $explicitEvents) {
            if (-not $events.ContainsKey($eventId)) { continue }
            $event = $events[$eventId]
            $explicitThreads = @()
            if ($event.data.Contains('explicit_thread_ids')) { $explicitThreads = @($event.data.explicit_thread_ids) }
            if ($explicitThreads -ccontains $threadId) {
                $related += $eventId
                $eventRelated = @()
                if ($event.data.Contains('related_thread_ids')) { $eventRelated = @($event.data.related_thread_ids) }
                $event.data['related_thread_ids'] = @($eventRelated + $threadId | Sort-Object -Unique)
                $eventEvidence = @()
                if ($event.data.Contains('correlation_evidence')) { $eventEvidence = @($event.data.correlation_evidence) }
                $event.data['correlation_evidence'] = @($eventEvidence + ,[ordered]@{
                    thread_source_id = $threadId
                    reason_code = 'RECIPROCAL_EXPLICIT_SOURCE_REFERENCE'
                } | Sort-Object thread_source_id -Unique)
                $linkCount++
            }
        }
        if ($related.Count -gt 0) {
            $thread.data['related_event_ids'] = @($related | Sort-Object -Unique)
            $thread.data['correlation_evidence'] = @($related | Sort-Object | ForEach-Object {
                [ordered]@{
                    event_source_id = $_
                    reason_code = 'RECIPROCAL_EXPLICIT_SOURCE_REFERENCE'
                }
            })
        }
    }
    return $linkCount
}

function Write-AtomicUtf8 {
    param([string]$Path, [string]$Content, [string]$InjectedFault)
    $directory = Split-Path -Parent $Path
    [System.IO.Directory]::CreateDirectory($directory) | Out-Null
    $temporary = Join-Path $directory ('.tmp-' + [guid]::NewGuid().ToString('N'))
    $backup = Join-Path $directory ('.bak-' + [guid]::NewGuid().ToString('N'))
    try {
        [System.IO.File]::WriteAllText($temporary, $Content, [System.Text.UTF8Encoding]::new($false))
        if ($InjectedFault -ceq 'before_replace') { Throw-Code 'FAULT_INJECTED_BEFORE_REPLACE' }
        if ([System.IO.File]::Exists($Path)) {
            [System.IO.File]::Replace($temporary, $Path, $backup, $true)
            if ([System.IO.File]::Exists($backup)) { [System.IO.File]::Delete($backup) }
        } else {
            [System.IO.File]::Move($temporary, $Path)
        }
    } finally {
        if ([System.IO.File]::Exists($temporary)) { [System.IO.File]::Delete($temporary) }
        if ([System.IO.File]::Exists($backup)) { [System.IO.File]::Delete($backup) }
    }
}

$resolvedRoot = Assert-StateRoot $StateRoot
$resolvedInput = [System.IO.Path]::GetFullPath($InputPath)
if (Test-PathContained $resolvedInput $resolvedRoot) { Throw-Code 'INPUT_INSIDE_STATE_ROOT' }
if (-not (Test-Path -LiteralPath $resolvedInput -PathType Leaf)) { Throw-Code 'INPUT_NOT_FOUND' }

$target = Join-Path $resolvedRoot 'correlated\v1\records.jsonl'
$inputResult = Read-NormalizedJsonl $resolvedInput
if ($inputResult.errors.Count -gt 0) {
    $rejection = [ordered]@{ errors = @($inputResult.errors) }
    if (@($inputResult.errors.code) -ccontains 'UNSUPPORTED_SCHEMA') {
        $rejection['action'] = 'MIGRATE_OR_ROLL_BACK'
        $rejection['guidance'] = 'Use an approved migration to schema v1, or restore the last supported records.jsonl before retrying.'
    }
    throw ('STATE_INPUT_REJECTED:' + ($rejection | ConvertTo-Json -Depth 5 -Compress))
}

$existingResult = Read-NormalizedJsonl $target
if ($existingResult.errors.Count -gt 0) {
    $rejection = [ordered]@{ errors = @($existingResult.errors) }
    if (@($existingResult.errors.code) -ccontains 'UNSUPPORTED_SCHEMA') {
        $rejection['action'] = 'MIGRATE_OR_ROLL_BACK'
        $rejection['guidance'] = 'Use an approved migration to schema v1, or restore the last supported records.jsonl before retrying.'
    }
    throw ('EXISTING_STATE_INVALID:' + ($rejection | ConvertTo-Json -Depth 5 -Compress))
}

$combined = @($existingResult.records) + @($inputResult.records)
$merged = @(Merge-Records $combined)
$cutoff = $RetentionReferenceUtc.ToUniversalTime().AddDays(-$RetentionDays)
$retained = @($merged | Where-Object { [datetimeoffset]::Parse($_.observed_at).ToUniversalTime() -ge $cutoff })
$expiredCount = $merged.Count - $retained.Count
$correlationCount = Add-ConservativeCorrelations $retained
$finalRecords = @(Merge-Records $retained)
$lines = @($finalRecords | ForEach-Object { Convert-ToCanonicalJson $_ })
$content = if ($lines.Count -eq 0) { '' } else { [string]::Join([Environment]::NewLine, $lines) + [Environment]::NewLine }
Write-AtomicUtf8 $target $content $FaultInjection

$relativePath = 'correlated/v1/records.jsonl'
[ordered]@{
    status = 'committed'
    path = $relativePath
    input_count = $inputResult.records.Count
    previous_count = $existingResult.records.Count
    stored_count = $finalRecords.Count
    deduplicated_count = $combined.Count - $merged.Count
    expired_count = $expiredCount
    correlated_pair_count = $correlationCount
    retention_days = $RetentionDays
    warnings = @()
} | ConvertTo-Json -Depth 4 -Compress
