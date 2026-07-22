[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$StateRoot,

    [Parameter(Mandatory = $true)]
    [string]$InputPath,

    [Parameter(Mandatory = $true)]
    [string]$OutputPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Throw-Code { param([string]$Code) throw $Code }
function Get-FullPath { param([string]$Path) return [System.IO.Path]::GetFullPath($Path).TrimEnd([char[]]@('\','/')) }
function Test-Contained {
    param([string]$Path, [string]$Root)
    return [System.IO.Path]::GetFullPath($Path).StartsWith((Get-FullPath $Root) + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)
}
function Get-Value {
    param($Object, [string]$Name)
    if ($null -eq $Object) { return $null }
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property) { return $null }
    return ,$property.Value
}
function Has-Field { param($Object,[string]$Name) return $null -ne $Object -and $null -ne $Object.PSObject.Properties[$Name] }
function Require-Field { param($Object,[string]$Name) if (-not (Has-Field $Object $Name) -or $null -eq (Get-Value $Object $Name)) { Throw-Code 'INVALID_INTAKE_RECORD' } }
function Convert-String {
    param($Value, [int]$Maximum = 500)
    if ($Value -isnot [string] -or [string]::IsNullOrWhiteSpace($Value) -or $Value.Length -gt $Maximum) { Throw-Code 'INVALID_INTAKE_RECORD' }
    return $Value.Trim()
}
function Convert-NullableString {
    param($Value, [int]$Maximum = 500)
    if ($null -eq $Value) { return $null }
    return Convert-String $Value $Maximum
}
function Convert-Timestamp {
    param($Value)
    $parsed = [datetimeoffset]::MinValue
    if ($Value -isnot [string] -or -not [datetimeoffset]::TryParse($Value,[System.Globalization.CultureInfo]::InvariantCulture,[System.Globalization.DateTimeStyles]::RoundtripKind,[ref]$parsed)) { Throw-Code 'INVALID_INTAKE_RECORD' }
    return $parsed.ToString('o',[System.Globalization.CultureInfo]::InvariantCulture)
}
function Convert-NullableTimestamp { param($Value) if ($null -eq $Value) { return $null }; return Convert-Timestamp $Value }
function Resolve-TimeZone {
    param([string]$Id)
    $candidates = @($Id)
    switch ($Id) {
        'America/New_York' { $candidates += 'Eastern Standard Time' }
        'America/Chicago' { $candidates += 'Central Standard Time' }
        'America/Denver' { $candidates += 'Mountain Standard Time' }
        'America/Los_Angeles' { $candidates += 'Pacific Standard Time' }
        'Etc/UTC' { $candidates += 'UTC' }
    }
    foreach ($candidate in $candidates) {
        try { return [System.TimeZoneInfo]::FindSystemTimeZoneById($candidate) } catch { }
    }
    return $null
}
function Convert-EventBoundary {
    param($Value, $TimezoneValue, [bool]$IsAllDay, [bool]$Nullable)
    if ($null -eq $Value) { return [ordered]@{ resolved=$null; original=$null } }
    $text = Convert-String $Value 100
    if ($IsAllDay) {
        $date = [datetime]::MinValue
        $zone = if ($null -eq $TimezoneValue) { $null } else { Resolve-TimeZone ([string]$TimezoneValue) }
        if ($null -ne $zone -and [datetime]::TryParseExact($text,'yyyy-MM-dd',[System.Globalization.CultureInfo]::InvariantCulture,[System.Globalization.DateTimeStyles]::None,[ref]$date)) {
            $unspecified = [datetime]::SpecifyKind($date,[System.DateTimeKind]::Unspecified)
            $offset = $zone.GetUtcOffset($unspecified)
            return [ordered]@{ resolved=([datetimeoffset]::new($unspecified,$offset).ToString('o',[System.Globalization.CultureInfo]::InvariantCulture)); original=$text }
        }
    } else {
        $parsed = [datetimeoffset]::MinValue
        if ([datetimeoffset]::TryParse($text,[System.Globalization.CultureInfo]::InvariantCulture,[System.Globalization.DateTimeStyles]::RoundtripKind,[ref]$parsed)) {
            return [ordered]@{ resolved=$parsed.ToString('o',[System.Globalization.CultureInfo]::InvariantCulture); original=$text }
        }
    }
    if ($Nullable) { return [ordered]@{ resolved=$null; original=$null } }
    Throw-Code 'INVALID_INTAKE_EVENT_TIME'
}
function Convert-Codes {
    param($Value)
    if ($null -eq $Value) { return @() }
    if ($Value -is [string] -or $Value -isnot [System.Collections.IEnumerable]) { Throw-Code 'INVALID_INTAKE_RECORD' }
    $result = @()
    foreach ($code in $Value) {
        $text = Convert-String $code 500
        if ($text -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._:@|+/-]{0,499}$') { Throw-Code 'INVALID_INTAKE_RECORD' }
        $result += $text
    }
    return @($result | Sort-Object -Unique)
}
function Assert-Privacy {
    param($Value)
    if ($null -eq $Value) { return }
    if ($Value -is [string]) {
        if ($Value -match '(?i)\bBearer\s+[A-Za-z0-9._~+/=-]{8,}' -or
            $Value -match '(?i)(api[_-]?key|access[_-]?token|refresh[_-]?token|secret|password)\s*[:=]\s*\S+' -or
            $Value -match '\b\d{3}-\d{2}-\d{4}\b') { Throw-Code 'PROHIBITED_INTAKE_VALUE' }
    } elseif ($Value -is [pscustomobject]) {
        foreach ($property in $Value.PSObject.Properties) {
            if ($property.Name -match '(?i)(^|_)(body|description|html_body|raw_body|raw_headers|attachment|attachments|token|access_token|refresh_token|secret|password|api_key|ssn|identity_document)($|_)') { Throw-Code 'PROHIBITED_INTAKE_FIELD' }
            Assert-Privacy $property.Value
        }
    } elseif ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]) {
        foreach ($item in $Value) { Assert-Privacy $item }
    }
}
function Assert-Priority {
    param($Value)
    $priority = Convert-String $Value 16
    if (@('low','medium','high','urgent') -cnotcontains $priority) { Throw-Code 'INVALID_INTAKE_PRIORITY' }
    return $priority
}
function Get-EventSourceId {
    param($Event)
    $calendarId = Convert-String (Get-Value $Event 'calendar_id') 1024
    $eventId = Convert-String (Get-Value $Event 'event_id') 1024
    $instanceKey = Get-Value $Event 'instance_key'
    if ($null -eq $instanceKey) {
        $candidate = $calendarId + ':' + $eventId
        if ($candidate -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$') { Throw-Code 'INVALID_INTAKE_ID' }
        return $candidate
    }
    $instanceText = Convert-String $instanceKey 2048
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($instanceText)
    $hash = [System.Security.Cryptography.SHA256]::Create()
    try { $hex = -join ($hash.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) } finally { $hash.Dispose() }
    return 'gcal-' + $hex.Substring(0,32)
}
function Write-Atomic {
    param([string]$Path,[string]$Content)
    $directory = Split-Path -Parent $Path
    [System.IO.Directory]::CreateDirectory($directory) | Out-Null
    $temporary = Join-Path $directory ('.tmp-' + [guid]::NewGuid().ToString('N'))
    try {
        [System.IO.File]::WriteAllText($temporary,$Content,[System.Text.UTF8Encoding]::new($false))
        if ([System.IO.File]::Exists($Path)) { [System.IO.File]::Replace($temporary,$Path,$null,$true) }
        else { [System.IO.File]::Move($temporary,$Path) }
    } finally {
        if ([System.IO.File]::Exists($temporary)) { [System.IO.File]::Delete($temporary) }
    }
}

$root = Get-FullPath $StateRoot
if ((Split-Path -Leaf $root) -cne 'state' -or (Split-Path -Leaf (Split-Path -Parent $root)) -cne '.codex') { Throw-Code 'INVALID_STATE_ROOT' }
$inputFile = [System.IO.Path]::GetFullPath($InputPath)
$outputFile = [System.IO.Path]::GetFullPath($OutputPath)
if (Test-Contained $inputFile $root -or Test-Contained $outputFile $root) { Throw-Code 'ADAPTER_PATH_INSIDE_STATE_ROOT' }
if ($inputFile -ceq $outputFile) { Throw-Code 'ADAPTER_PATH_COLLISION' }
if (-not (Test-Path -LiteralPath $inputFile -PathType Leaf)) { Throw-Code 'INTAKE_INPUT_NOT_FOUND' }
try { $handoff = [System.IO.File]::ReadAllText($inputFile) | ConvertFrom-Json -ErrorAction Stop } catch { Throw-Code 'MALFORMED_INTAKE_JSON' }
Assert-Privacy $handoff
if ((Get-Value $handoff 'schema_version') -cne 'intake-handoff-v1') { Throw-Code 'UNSUPPORTED_INTAKE_SCHEMA' }
foreach ($name in @('run_id','observed_at','gmail','google_calendar')) { Require-Field $handoff $name }
$runId = Convert-String (Get-Value $handoff 'run_id') 128
$observedAt = Convert-Timestamp (Get-Value $handoff 'observed_at')
$gmail = Get-Value $handoff 'gmail'
$calendar = Get-Value $handoff 'google_calendar'
foreach ($source in @($gmail,$calendar)) { Require-Field $source 'status' }
$gmailStatus = Convert-String (Get-Value $gmail 'status') 16
$calendarStatus = Convert-String (Get-Value $calendar 'status') 16
foreach ($status in @($gmailStatus,$calendarStatus)) { if (@('complete','partial','failed','not_run') -cnotcontains $status) { Throw-Code 'INVALID_INTAKE_STATUS' } }
$overall = if ($gmailStatus -ceq 'complete' -and $calendarStatus -ceq 'complete') { 'complete' } elseif ($gmailStatus -ceq 'failed' -and $calendarStatus -ceq 'failed') { 'failed' } else { 'partial' }
$records = @()
$threadCollection = if (Has-Field $gmail 'threads') { $gmail.PSObject.Properties['threads'].Value } else { @() }
foreach ($thread in @($threadCollection)) {
    foreach ($field in @('thread_id','last_message_at','classification','priority','human_review_required','status')) { Require-Field $thread $field }
    if (-not (Has-Field $thread 'subject')) { Throw-Code 'INVALID_INTAKE_RECORD' }
    $review = Get-Value $thread 'human_review_required'
    if ($review -isnot [bool]) { Throw-Code 'INVALID_INTAKE_RECORD' }
    $sourceId = Convert-String (Get-Value $thread 'thread_id') 128
    if ($sourceId -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$') { Throw-Code 'INVALID_INTAKE_ID' }
    $records += ,[ordered]@{
        schema_version = '1'; record_type = 'thread'; source = 'gmail'; source_id = $sourceId
        observed_at = Convert-Timestamp (Get-Value $thread 'last_message_at')
        data = [ordered]@{
            title = Convert-NullableString (Get-Value $thread 'subject') 160
            last_message_at = Convert-Timestamp (Get-Value $thread 'last_message_at')
            classification = Convert-String (Get-Value $thread 'classification') 64
            priority = Assert-Priority (Get-Value $thread 'priority')
            status = Convert-String (Get-Value $thread 'status') 64
            review_status = Convert-NullableString (Get-Value $thread 'review_status') 64
            message_ids = @(Convert-Codes (Get-Value $thread 'message_ids'))
            reason_codes = @(Convert-Codes (Get-Value $thread 'reasons'))
            risk_flags = @(Convert-Codes (Get-Value $thread 'risks'))
            human_review_required = [bool]$review
        }
    }
}
$eventCollection = if (Has-Field $calendar 'events') { $calendar.PSObject.Properties['events'].Value } else { @() }
foreach ($event in @($eventCollection)) {
    foreach ($field in @('calendar_id','event_id','classification','priority','conflict_status','human_review_required')) { Require-Field $event $field }
    foreach ($field in @('title','start_original','end_original','timezone')) { if (-not (Has-Field $event $field)) { Throw-Code 'INVALID_INTAKE_RECORD' } }
    $classification = Convert-String (Get-Value $event 'classification') 64
    $conflict = Convert-String (Get-Value $event 'conflict_status') 16
    $review = Get-Value $event 'human_review_required'
    if ($review -isnot [bool]) { Throw-Code 'INVALID_INTAKE_RECORD' }
    $nullable = $classification -ceq 'unknown_or_needs_review' -and $conflict -ceq 'unknown' -and [bool]$review
    $isAllDay = $false
    if ((Has-Field $event 'is_all_day') -and $null -ne (Get-Value $event 'is_all_day')) {
        if ((Get-Value $event 'is_all_day') -isnot [bool]) { Throw-Code 'INVALID_INTAKE_RECORD' }
        $isAllDay = [bool](Get-Value $event 'is_all_day')
    }
    if (-not $nullable -and ($null -eq (Get-Value $event 'title') -or $null -eq (Get-Value $event 'start_original') -or $null -eq (Get-Value $event 'end_original') -or ($isAllDay -and $null -eq (Get-Value $event 'timezone')))) { Throw-Code 'INCONSISTENT_NULLABLE_EVENT' }
    $timezoneValue = Get-Value $event 'timezone'
    $startInfo = Convert-EventBoundary (Get-Value $event 'start_original') $timezoneValue $isAllDay $nullable
    $endInfo = Convert-EventBoundary (Get-Value $event 'end_original') $timezoneValue $isAllDay $nullable
    if ($nullable -and ($null -eq $startInfo.resolved -or $null -eq $endInfo.resolved -or [datetimeoffset]::Parse($endInfo.resolved) -le [datetimeoffset]::Parse($startInfo.resolved))) {
        $startInfo.resolved = $null
        $endInfo.resolved = $null
    }
    $data = [ordered]@{
        title = Convert-NullableString (Get-Value $event 'title') 160
        start = $startInfo.resolved
        end = $endInfo.resolved
        start_original = $startInfo.original
        end_original = $endInfo.original
        timezone = Convert-NullableString $timezoneValue 128
        is_all_day = $isAllDay
        classification = $classification
        priority = Assert-Priority (Get-Value $event 'priority')
        conflict_status = $conflict
        conflict_with = @(Convert-Codes (Get-Value $event 'conflict_with'))
        reason_codes = @(Convert-Codes (Get-Value $event 'reasons'))
        risk_flags = @(Convert-Codes (Get-Value $event 'risks'))
        human_review_required = [bool]$review
        calendar_id = Convert-String (Get-Value $event 'calendar_id') 1024
        event_id = Convert-String (Get-Value $event 'event_id') 1024
    }
    foreach ($field in @('instance_key','response_status','sensitivity','review_status')) {
        if ((Has-Field $event $field) -and $null -ne (Get-Value $event $field)) { $data[$field] = Convert-String (Get-Value $event $field) 500 }
    }
    if ((Has-Field $event 'cancelled') -and $null -ne (Get-Value $event 'cancelled')) {
        if ((Get-Value $event 'cancelled') -isnot [bool]) { Throw-Code 'INVALID_INTAKE_RECORD' }
        $data['cancelled'] = [bool](Get-Value $event 'cancelled')
    }
    $records += ,[ordered]@{
        schema_version = '1'; record_type = 'event'; source = 'google_calendar'; source_id = Get-EventSourceId $event
        observed_at = $observedAt; data = $data
    }
}
$warningCodes = @()
$gmailWarnings = if (Has-Field $gmail 'warnings') { $gmail.PSObject.Properties['warnings'].Value } else { @() }
$calendarWarnings = if (Has-Field $calendar 'warnings') { $calendar.PSObject.Properties['warnings'].Value } else { @() }
foreach ($code in @($gmailWarnings)) { $warningCodes += 'GMAIL_' + (Convert-String $code 48).ToUpperInvariant() }
foreach ($code in @($calendarWarnings)) { $warningCodes += 'GOOGLE_CALENDAR_' + (Convert-String $code 48).ToUpperInvariant() }
$records += ,[ordered]@{
    schema_version = '1'; record_type = 'run'; source = 'coordinator'; source_id = $runId; observed_at = $observedAt
    data = [ordered]@{ status = $overall; sources = [ordered]@{ gmail = $gmailStatus; google_calendar = $calendarStatus }; warnings = @($warningCodes | Sort-Object -Unique) }
}
$lines = @($records | Sort-Object record_type,source_id | ForEach-Object { $_ | ConvertTo-Json -Depth 12 -Compress })
Write-Atomic $outputFile ([string]::Join([Environment]::NewLine,$lines) + [Environment]::NewLine)
[ordered]@{ status='adapted'; path=$outputFile; thread_count=@($records | Where-Object record_type -eq 'thread').Count; event_count=@($records | Where-Object record_type -eq 'event').Count; run_status=$overall } | ConvertTo-Json -Compress
