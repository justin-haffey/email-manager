[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$StateRoot,

    [Parameter(Mandatory = $true)]
    [string]$OutputPath,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d{4}-\d{2}-\d{2}$')]
    [string]$BriefDate,

    [string]$UserTimeZone = 'America/New_York',

    [ValidateRange(1, 100)]
    [int]$ItemLimit = 20,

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

function Get-PropertyValue {
    param($Object, [string]$Name)
    if ($null -eq $Object) { return $null }
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property) { return $null }
    return ,$property.Value
}

function Test-HasProperty {
    param($Object, [string]$Name)
    return $null -ne $Object -and $null -ne $Object.PSObject.Properties[$Name]
}

function Get-PropertyNames {
    param($Object)
    if ($null -eq $Object) { return @() }
    return @($Object.PSObject.Properties.Name)
}

function Add-WarningCode {
    param([System.Collections.Generic.HashSet[string]]$Set, [string]$Code)
    [void]$Set.Add($Code)
}

function Get-ValidatedSourceStatus {
    param($Sources, [string]$Name, [System.Collections.Generic.HashSet[string]]$Warnings)
    if ($null -eq $Sources -or -not (Test-HasProperty $Sources $Name)) { return 'missing' }
    $value = Get-PropertyValue $Sources $Name
    if ($value -is [string] -and @('complete','partial','failed','not_run') -ccontains $value) { return $value }
    Add-WarningCode $Warnings ('INVALID_' + $Name.ToUpperInvariant() + '_STATUS')
    return 'unknown'
}

function Format-StatusDisplay {
    param([string]$Status)
    switch ($Status) {
        'complete' { return 'Complete' }
        'partial' { return 'Partial' }
        'failed' { return 'Failed' }
        'not_run' { return 'Not Run' }
        'missing' { return 'Missing' }
        default { return 'Unknown' }
    }
}

function Escape-UntrustedMarkdown {
    param($Value, [string]$Fallback = 'Not provided')
    if ($null -eq $Value) { return $Fallback }
    $text = [string]$Value
    $text = [System.Text.RegularExpressions.Regex]::Replace($text, '\s+', ' ').Trim()
    if ($text.Length -eq 0) { return $Fallback }
    if ($text.Length -gt 500) { $text = $text.Substring(0, 500) + '...' }
    $escaped = [System.Security.SecurityElement]::Escape($text)
    foreach ($pair in @(
        @('\', '\\'), @('`', '\`'), @('*', '\*'), @('_', '\_'),
        @('[', '\['), @(']', '\]'), @('(', '\('), @(')', '\)'),
        @('#', '\#'), @('!', '\!'), @('|', '\|'), @('{', '\{'), @('}', '\}')
    )) {
        $escaped = $escaped.Replace($pair[0], $pair[1])
    }
    return $escaped
}

function Resolve-TimeZone {
    param([string]$Id)
    try { return [System.TimeZoneInfo]::FindSystemTimeZoneById($Id) } catch {
        if ($Id -ceq 'America/New_York') {
            try { return [System.TimeZoneInfo]::FindSystemTimeZoneById('Eastern Standard Time') } catch { Throw-Code 'UNSUPPORTED_TIME_ZONE' }
        }
        Throw-Code 'UNSUPPORTED_TIME_ZONE'
    }
}

function Parse-TimestampOrNull {
    param($Value)
    if ($Value -isnot [string]) { return $null }
    $parsed = [datetimeoffset]::MinValue
    if ([datetimeoffset]::TryParse(
            $Value,
            [System.Globalization.CultureInfo]::InvariantCulture,
            [System.Globalization.DateTimeStyles]::RoundtripKind,
            [ref]$parsed)) {
        return $parsed
    }
    return $null
}

function Get-PriorityRank {
    param($Data)
    $priority = [string](Get-PropertyValue $Data 'priority')
    switch ($priority) {
        'urgent' { return 0 }
        'high' { return 1 }
        'medium' { return 2 }
        'low' { return 3 }
        default { return 4 }
    }
}

function New-RecordView {
    param($Record, [System.Collections.Generic.HashSet[string]]$Warnings)
    if ($Record -isnot [pscustomobject]) { Add-WarningCode $Warnings 'INVALID_STATE_RECORD'; return $null }
    if ((Get-PropertyValue $Record 'schema_version') -cne '1') { Add-WarningCode $Warnings 'UNSUPPORTED_STATE_SCHEMA'; return $null }
    $type = [string](Get-PropertyValue $Record 'record_type')
    if (@('thread','event','run','decision') -cnotcontains $type) { Add-WarningCode $Warnings 'INVALID_STATE_RECORD'; return $null }
    $data = Get-PropertyValue $Record 'data'
    if ($null -eq $data -or $data -isnot [pscustomobject]) { Add-WarningCode $Warnings 'INVALID_STATE_RECORD'; return $null }
    $rawSourceId = Get-PropertyValue $Record 'source_id'
    $sourceValid = $rawSourceId -is [string] -and $rawSourceId -cmatch '^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$'
    $safeSourceId = if ($sourceValid) { [string]$rawSourceId } else { Add-WarningCode $Warnings 'UNSAFE_OR_MISSING_SOURCE_ID'; 'unknown-source' }
    $observed = Parse-TimestampOrNull (Get-PropertyValue $Record 'observed_at')
    if ($null -eq $observed) { Add-WarningCode $Warnings 'INVALID_STATE_RECORD' }
    $sortTime = $observed
    if ($type -ceq 'thread') {
        $candidate = Parse-TimestampOrNull (Get-PropertyValue $data 'last_message_at')
        if ($null -ne $candidate) { $sortTime = $candidate }
    } elseif ($type -ceq 'event') {
        $candidate = Parse-TimestampOrNull (Get-PropertyValue $data 'start')
        if ($null -ne $candidate) { $sortTime = $candidate }
    }
    if ($null -eq $sortTime) { $sortTime = [datetimeoffset]::MaxValue }
    return [pscustomobject]@{
        Record = $Record
        Type = $type
        Data = $data
        SafeSourceId = $safeSourceId
        SourceValid = $sourceValid
        ObservedAt = $observed
        SortTime = $sortTime
        PriorityRank = Get-PriorityRank $data
    }
}

function Sort-RecordViews {
    param([object[]]$Items)
    return @($Items | Sort-Object -Property PriorityRank, SortTime, SafeSourceId)
}

function Test-UncertainRecord {
    param($View)
    $review = Get-PropertyValue $View.Data 'human_review_required'
    if ($review -is [bool] -and $review) { return $true }
    $classification = [string](Get-PropertyValue $View.Data 'classification')
    if (@('needs_human_review','unknown_or_needs_review') -ccontains $classification) { return $true }
    $confidence = Get-PropertyValue $View.Data 'confidence'
    if ($null -ne $confidence) {
        try { if ([double]$confidence -lt 0.5) { return $true } } catch { return $true }
    }
    return -not $View.SourceValid
}

function Format-Confidence {
    param($Value)
    if ($null -eq $Value) { return 'Unknown' }
    try {
        $number = [double]$Value
        if ($number -lt 0 -or $number -gt 1 -or [double]::IsNaN($number) -or [double]::IsInfinity($number)) { return 'Unknown' }
        return [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, '{0:0.00}', $number)
    } catch { return 'Unknown' }
}

function Format-Risks {
    param($Value)
    if ($null -eq $Value) { return 'None' }
    $items = @()
    if ($Value -is [string]) { $items = @($Value) }
    elseif ($Value -is [System.Collections.IEnumerable]) { $items = @($Value) }
    if ($items.Count -eq 0) { return 'None' }
    return [string]::Join(', ', @($items | ForEach-Object { Escape-UntrustedMarkdown $_ } | Sort-Object -Unique))
}

function Format-RecordItem {
    param($View, [bool]$IncludeTime, [System.TimeZoneInfo]$TimeZone)
    $data = $View.Data
    $prefix = '- '
    if ($IncludeTime) {
        $isAllDay = Get-PropertyValue $data 'is_all_day'
        $start = Parse-TimestampOrNull (Get-PropertyValue $data 'start')
        if ($isAllDay -is [bool] -and $isAllDay) {
            $prefix += 'All day -- '
        } elseif ($null -ne $start) {
            $local = [System.TimeZoneInfo]::ConvertTime($start, $TimeZone)
            $prefix += $local.ToString('h:mm tt', [System.Globalization.CultureInfo]::InvariantCulture) + ' -- '
        } else {
            $prefix += 'Time unknown -- '
        }
    }
    $title = Escape-UntrustedMarkdown (Get-PropertyValue $data 'title') 'Title unavailable'
    $whyValue = Get-PropertyValue $data 'why'
    if ($null -eq $whyValue -and $null -ne (Get-PropertyValue $data 'reason_codes')) {
        $why = 'Reason codes: ' + (Format-Risks (Get-PropertyValue $data 'reason_codes'))
    } else {
        $why = Escape-UntrustedMarkdown $whyValue
    }
    $next = Escape-UntrustedMarkdown (Get-PropertyValue $data 'next_action')
    $confidence = Format-Confidence (Get-PropertyValue $data 'confidence')
    $risks = Format-Risks (Get-PropertyValue $data 'risk_flags')
    return $prefix + '**' + $title + '** -- Source: `' + $View.SafeSourceId + '`; Why: ' + $why + '; Next: ' + $next + '; Confidence: ' + $confidence + '; Risks: ' + $risks
}

function Get-EventDateText {
    param($View,[System.TimeZoneInfo]$TimeZone)
    $isAllDay = Get-PropertyValue $View.Data 'is_all_day'
    $original = Get-PropertyValue $View.Data 'start_original'
    if ($isAllDay -is [bool] -and $isAllDay -and $original -is [string] -and $original -cmatch '^\d{4}-\d{2}-\d{2}$') { return $original }
    $start = Parse-TimestampOrNull (Get-PropertyValue $View.Data 'start')
    if ($null -eq $start) { return $null }
    return [System.TimeZoneInfo]::ConvertTime($start,$TimeZone).ToString('yyyy-MM-dd')
}

function Add-Section {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        [string]$Heading,
        [object[]]$Items,
        [bool]$IncludeTime,
        [System.TimeZoneInfo]$TimeZone,
        [int]$Limit
    )
    $Lines.Add("## $Heading")
    $ordered = @(Sort-RecordViews $Items)
    if ($ordered.Count -eq 0) {
        $Lines.Add('- None.')
    } else {
        foreach ($item in @($ordered | Select-Object -First $Limit)) {
            $Lines.Add((Format-RecordItem $item $IncludeTime $TimeZone))
        }
        if ($ordered.Count -gt $Limit) {
            $omitted = $ordered.Count - $Limit
            $Lines.Add("- _$omitted additional item(s) omitted by the deterministic section limit._")
        }
    }
    $Lines.Add('')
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
$briefsRoot = Join-Path $resolvedRoot 'daily-briefs'
$resolvedOutput = [System.IO.Path]::GetFullPath($OutputPath)
if (-not (Test-PathContained $resolvedOutput $briefsRoot) -or [System.IO.Path]::GetExtension($resolvedOutput) -cne '.md') {
    Throw-Code 'OUTPUT_OUTSIDE_DAILY_BRIEFS'
}
$briefDateValue = [datetime]::MinValue
if (-not [datetime]::TryParseExact($BriefDate, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$briefDateValue)) {
    Throw-Code 'INVALID_BRIEF_DATE'
}
$timeZone = Resolve-TimeZone $UserTimeZone
$statePath = Join-Path $resolvedRoot 'correlated\v1\records.jsonl'
if (-not (Test-Path -LiteralPath $statePath -PathType Leaf)) { Throw-Code 'CORRELATED_STATE_NOT_FOUND' }

$warnings = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
$views = @()
$lineNumber = 0
foreach ($line in [System.IO.File]::ReadLines($statePath)) {
    $lineNumber++
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    try {
        $parsed = $line | ConvertFrom-Json -ErrorAction Stop
        $view = New-RecordView $parsed $warnings
        if ($null -ne $view) { $views += ,$view }
    } catch {
        Add-WarningCode $warnings 'MALFORMED_STATE_LINE'
    }
}

$runs = @($views | Where-Object Type -eq 'run' | Sort-Object -Property @{ Expression = { if ($null -eq $_.ObservedAt) { [datetimeoffset]::MinValue } else { $_.ObservedAt } }; Descending = $true }, @{ Expression = { $_.SafeSourceId }; Descending = $true })
$gmailStatus = 'missing'
$calendarStatus = 'missing'
$runStatus = 'missing'
if ($runs.Count -eq 0) {
    Add-WarningCode $warnings 'MISSING_RUN_STATUS'
} else {
    $latestRun = $runs[0]
    $sources = Get-PropertyValue $latestRun.Data 'sources'
    $sourceNames = @(Get-PropertyNames $sources)
    if ($sourceNames.Count -ne 2 -or $sourceNames -cnotcontains 'gmail' -or $sourceNames -cnotcontains 'google_calendar') {
        Add-WarningCode $warnings 'INVALID_SOURCE_STATUS_SET'
    }
    $gmailStatus = Get-ValidatedSourceStatus $sources 'gmail' $warnings
    $calendarStatus = Get-ValidatedSourceStatus $sources 'google_calendar' $warnings
    $runStatus = if ($gmailStatus -ceq 'complete' -and $calendarStatus -ceq 'complete') {
        'complete'
    } elseif ($gmailStatus -ceq 'failed' -and $calendarStatus -ceq 'failed') {
        'failed'
    } else {
        'partial'
    }
    $rawRunStatus = Get-PropertyValue $latestRun.Data 'status'
    if ($rawRunStatus -isnot [string] -or @('complete','partial','failed') -cnotcontains $rawRunStatus) {
        Add-WarningCode $warnings 'INVALID_RUN_STATUS'
    } elseif ($rawRunStatus -cne $runStatus) {
        Add-WarningCode $warnings 'RUN_STATUS_CONTRADICTION'
    }
    if ($runStatus -cne 'complete') { Add-WarningCode $warnings ('RUN_' + $runStatus.ToUpperInvariant()) }
    $upstreamWarnings = Get-PropertyValue $latestRun.Data 'warnings'
    if ($null -ne $upstreamWarnings) {
        foreach ($code in @($upstreamWarnings)) {
            if ($code -is [string] -and $code -cmatch '^[A-Z][A-Z0-9_]{0,63}$') { Add-WarningCode $warnings ('UPSTREAM_' + $code) }
            else { Add-WarningCode $warnings 'UPSTREAM_WARNING' }
        }
    }
}

foreach ($pair in @(@('GMAIL',$gmailStatus), @('CALENDAR',$calendarStatus))) {
    if ($pair[1] -ceq 'missing') { Add-WarningCode $warnings ('MISSING_' + $pair[0] + '_STATUS') }
    elseif ($pair[1] -ceq 'partial' -or $pair[1] -ceq 'failed' -or $pair[1] -ceq 'not_run') { Add-WarningCode $warnings ($pair[0] + '_' + $pair[1].ToUpperInvariant()) }
}

$contentViews = @($views | Where-Object { $_.Type -in @('thread','event') })
$threads = @($contentViews | Where-Object Type -eq 'thread')
$events = @($contentViews | Where-Object Type -eq 'event')
$dateText = $briefDateValue.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
$tomorrowText = $briefDateValue.AddDays(1).ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
$laterUpcomingText = $briefDateValue.AddDays(2).ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
$eventsToday = @($events | Where-Object {
    (Get-EventDateText $_ $timeZone) -ceq $dateText
})
$eventsTomorrow = @($events | Where-Object {
    (Get-EventDateText $_ $timeZone) -ceq $tomorrowText
})
$eventsLaterUpcoming = @($events | Where-Object {
    (Get-EventDateText $_ $timeZone) -ceq $laterUpcomingText
})
$urgent = @($contentViews | Where-Object {
    $priority = [string](Get-PropertyValue $_.Data 'priority')
    $classification = [string](Get-PropertyValue $_.Data 'classification')
    $priority -ceq 'urgent' -or ($_.Type -ceq 'thread' -and $classification -ceq 'client_ops' -and $priority -ceq 'high')
})
$conflicts = @($events | Where-Object { @('soft','hard','unknown') -ccontains [string](Get-PropertyValue $_.Data 'conflict_status') })
$opportunities = @($threads | Where-Object { [string](Get-PropertyValue $_.Data 'classification') -ceq 'active_opportunity' })
$leads = @($threads | Where-Object { [string](Get-PropertyValue $_.Data 'classification') -ceq 'new_recruiter_lead' })
$lowQuality = @($threads | Where-Object { @('low_quality_recruiter','newsletter_or_noise') -ccontains [string](Get-PropertyValue $_.Data 'classification') })
$uncertain = @($contentViews | Where-Object { Test-UncertainRecord $_ })

$lines = [System.Collections.Generic.List[string]]::new()
$lines.Add("# Daily Brief -- $dateText")
$lines.Add('')
if ($warnings.Count -gt 0) {
    $lines.Add('> [!WARNING]')
    $lines.Add('> This brief may be incomplete or uncertain. Warning codes: ' + [string]::Join(', ', @($warnings | Sort-Object | ForEach-Object { '`' + $_ + '`' })))
    $lines.Add('')
}
$lines.Add('## Coverage')
$lines.Add('- Overall run: ' + (Format-StatusDisplay $runStatus))
$lines.Add('- Gmail: ' + (Format-StatusDisplay $gmailStatus))
$lines.Add('- Calendar: ' + (Format-StatusDisplay $calendarStatus))
$lines.Add('')
Add-Section $lines 'Urgent' $urgent $false $timeZone $ItemLimit
Add-Section $lines 'Conflicts' $conflicts $true $timeZone $ItemLimit
Add-Section $lines "Today's Calendar" $eventsToday $true $timeZone $ItemLimit
Add-Section $lines 'Tomorrow' $eventsTomorrow $true $timeZone $ItemLimit
Add-Section $lines 'Later Upcoming' $eventsLaterUpcoming $true $timeZone $ItemLimit
Add-Section $lines 'Active Opportunities' $opportunities $false $timeZone $ItemLimit
Add-Section $lines 'Recruiter Leads Worth Review' $leads $false $timeZone $ItemLimit
Add-Section $lines 'Low-Quality / Ignore' $lowQuality $false $timeZone $ItemLimit
Add-Section $lines 'Uncertain / Human Review' $uncertain $false $timeZone $ItemLimit

$content = [string]::Join([Environment]::NewLine, $lines) + [Environment]::NewLine
Write-AtomicUtf8 $resolvedOutput $content $FaultInjection
$relativeOutput = $resolvedOutput.Substring((Get-FullNormalizedPath $resolvedRoot).Length + 1).Replace('\','/')
[ordered]@{
    status = 'written'
    path = $relativeOutput
    record_count = $contentViews.Count
    rendered_section_item_count = $urgent.Count + $conflicts.Count + $eventsToday.Count + $eventsTomorrow.Count + $eventsLaterUpcoming.Count + $opportunities.Count + $leads.Count + $lowQuality.Count + $uncertain.Count
    run_status = $runStatus
    gmail_status = $gmailStatus
    calendar_status = $calendarStatus
    warning_codes = @($warnings | Sort-Object)
} | ConvertTo-Json -Depth 4 -Compress
