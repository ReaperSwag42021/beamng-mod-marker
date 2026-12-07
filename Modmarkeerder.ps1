param([string]$UserFolder = (Join-Path $env:LOCALAPPDATA 'BeamNG/BeamNG.drive/current'))

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
$mutex = [Threading.Mutex]::new($false, 'Local\BeamNGModmarkeerder')
$ownsMutex = $false

function Get-Game {
    Get-Process -Name 'BeamNG.drive.x64','BeamNG.drive.arm64' -ErrorAction SilentlyContinue
}

function Read-Map([string]$Path) {
    $map = @{}
    if (Test-Path -LiteralPath $Path) {
        $json = [IO.File]::ReadAllText($Path)
        if ($json.Trim() -eq '[]') { return $map }
        $decoded = ConvertFrom-Json -InputObject $json -ErrorAction Stop
        if ($decoded -isnot [pscustomobject]) { throw "Ongeldige lijst: $Path" }
        foreach ($property in $decoded.PSObject.Properties) { $map[$property.Name] = $property.Value }
    }
    return $map
}

function Write-Map([string]$Path, [hashtable]$Map) {
    $temp = $Path + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    try {
        $json = ConvertTo-Json -InputObject $Map -Depth 6 -Compress
        [IO.File]::WriteAllText($temp, $json, [Text.UTF8Encoding]::new($false))
        if ([IO.File]::Exists($Path)) { [IO.File]::Replace($temp, $Path, "$temp.bak"); [IO.File]::Delete("$temp.bak") }
        else { [IO.File]::Move($temp, $Path) }
    }
    finally {
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
}

function Get-Marks([string]$QueuePath, [string]$DismissalsPath) {
    $queued = Read-Map $QueuePath
    $dismissals = Read-Map $DismissalsPath
    foreach ($key in $queued.Keys) {
        $mark = $queued[$key]
        if (-not $mark.package) { continue }
        $id = [string]$mark.markId
        if ($dismissals.ContainsKey($key) -and [string]$dismissals[$key] -ceq $id) { continue }
        [pscustomobject]@{
            Key = $key
            Id = $id
            Name = $mark.name
            Model = $mark.model
            Package = $mark.package
            Config = $mark.config
            Category = if ($mark.category -eq 'work') {'Needs work/update'} else {'Verwijderlijst'}
        }
    }
}

function Export-Marks([string]$GameFolder, [string]$DesktopFolder) {
    $marks = @(Get-Marks $queue $dismissals | Sort-Object Name, Package)
    $result = $null
    if ($marks.Count) {
        $stamp = Get-Date -Format 'yyyy-MM-dd HHmmss-fff'
        $result = Join-Path $DesktopFolder ("BeamNG - gemarkeerde automods $stamp.txt")
        $lines = @('Gemarkeerde BeamNG-automods', 'Een pakket kan meer dan één voertuig bevatten.', '')
        foreach ($group in ($marks | Group-Object Category)) {
            $lines += $group.Name + ' (' + $group.Count + ')'
            foreach ($mark in $group.Group) {
                $lines += $mark.Name + ' (' + $mark.Model + ')'
                $lines += '  Pakket  ' + (Join-Path $GameFolder $mark.Package)
                if ($mark.Config) { $lines += '  Uitvoering  ' + $mark.Config }
                $lines += ''
            }
        }
        [IO.File]::WriteAllLines($result, [string[]]$lines, [Text.UTF8Encoding]::new($true))
    }
    if ([IO.File]::Exists($queue)) { Write-Map $queue @{} }
    if ([IO.File]::Exists($dismissals)) { Write-Map $dismissals @{} }
    return $result
}

function Install-Addon {
    $installed = Join-Path $UserFolder 'mods/modmarkeerder_beamng.zip'
    $addon = Join-Path $PSScriptRoot 'modmarkeerder_beamng.zip'
    if ((Test-Path -LiteralPath $installed) -and (Get-FileHash -LiteralPath $addon).Hash -eq
        (Get-FileHash -LiteralPath $installed).Hash) { return }
    if (@(Get-Game).Count) { throw 'Sluit BeamNG eenmalig om de bijgewerkte add-on te installeren.' }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $installed) | Out-Null
    Copy-Item -LiteralPath $addon -Destination $installed -Force
}

function Update-List {
    $marks = @(Get-Marks $queue $dismissals | Sort-Object Name, Package)
    $signature = ConvertTo-Json -InputObject $marks -Depth 3 -Compress
    if ($script:signature -eq $signature) { return }
    $selection = $list.SelectedItem
    $script:signature = $signature
    $list.ItemsSource = $marks
    if ($selection) {
        $list.SelectedItem = $marks | Where-Object { $_.Key -eq $selection.Key -and $_.Id -ceq $selection.Id } |
            Select-Object -First 1
    }
    $empty.Visibility = if ($marks.Count) {'Collapsed'} else {'Visible'}
    $count.Text = if ($marks.Count -eq 1) {'1 gemarkeerde mod'} else {"$($marks.Count) gemarkeerde mods"}
}

try {
    try { $ownsMutex = $mutex.WaitOne(0) }
    catch [Threading.AbandonedMutexException] { $ownsMutex = $true }
    if (-not $ownsMutex) { throw 'Modmarkeerder staat al open.' }
    if (-not (Test-Path -LiteralPath $UserFolder -PathType Container)) {
        throw 'BeamNG-gebruikersmap niet gevonden. Gebruik -UserFolder met het juiste pad.'
    }
    $desktop = [Environment]::GetFolderPath('DesktopDirectory')
    if (-not $desktop -or -not (Test-Path -LiteralPath $desktop -PathType Container)) {
        throw 'Windows-bureaublad niet gevonden.'
    }
    $settings = Join-Path $UserFolder 'settings'
    $queue = Join-Path $settings 'modmarkeerder_queue.json'
    $dismissals = Join-Path $settings 'modmarkeerder_dismissals.json'

    [xml]$layout = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Modmarkeerder.xaml') -Raw -Encoding UTF8
    $reader = [Xml.XmlNodeReader]::new($layout)
    $window = [Windows.Markup.XamlReader]::Load($reader)
    $window.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]::new((Join-Path $PSScriptRoot 'Modmarkeerder.ico')))
    $window.FindName('AppMark').Source = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]::new((Join-Path $PSScriptRoot 'Modmarkeerder.png')))
    $list = $window.FindName('ModList')
    $empty = $window.FindName('EmptyList')
    $count = $window.FindName('MarkCount')
    $status = $window.FindName('StatusText')
    $launch = $window.FindName('LaunchButton')
    $remove = $window.FindName('RemoveButton')
    $open = $window.FindName('OpenReportButton')
    $script:signature = $null
    $script:report = $null
    $script:wasRunning = $false
    $script:startingUntil = $null

    $list.Add_SelectionChanged({ $remove.IsEnabled = $null -ne $list.SelectedItem })
    $remove.Add_Click({
        $selected = $list.SelectedItem
        if (-not $selected) { return }
        try {
            $map = Read-Map $dismissals
            $map[$selected.Key] = $selected.Id
            Write-Map $dismissals $map
            Update-List
            $status.Text = "Markering verwijderd voor $($selected.Name)."
        }
        catch { $status.Text = $_.Exception.Message }
    })
    $launch.Add_Click({
        try {
            Install-Addon
            if (@(Get-Game).Count) { return }
            Start-Process 'steam://rungameid/284160'
            $script:startingUntil = (Get-Date).AddMinutes(5)
            $launch.IsEnabled = $false
            $status.Text = 'BeamNG wordt gestart. Kies Starten als de Steam-launcher opent.'
        }
        catch { $status.Text = $_.Exception.Message }
    })
    $open.Add_Click({
        try { if ($script:report) { Invoke-Item -LiteralPath $script:report } }
        catch { $status.Text = $_.Exception.Message }
    })

    $timer = [Windows.Threading.DispatcherTimer]::new()
    $timer.Interval = [TimeSpan]::FromMilliseconds(750)
    $timer.Add_Tick({
        try {
            $running = @(Get-Game).Count -gt 0
            if ($running -and -not $script:wasRunning) {
                $script:wasRunning = $true
                $script:startingUntil = $null
                $launch.IsEnabled = $false
                $status.Text = 'BeamNG draait. Gebruik Ctrl+Alt+F10 of Ctrl+Alt+F11 in een modauto.'
            } elseif (-not $running -and $script:wasRunning) {
                $script:report = Export-Marks $UserFolder $desktop
                $script:wasRunning = $false
                $launch.IsEnabled = $true
                $open.IsEnabled = [bool]$script:report
                $status.Text = if ($script:report) {'Lijst opgeslagen op je bureaublad.'} else {'Sessie afgesloten zonder markeringen.'}
            } elseif ($script:startingUntil -and (Get-Date) -ge $script:startingUntil) {
                $script:startingUntil = $null
                $launch.IsEnabled = $true
                $status.Text = 'BeamNG is nog niet gestart. Probeer opnieuw of start het spel via Steam.'
            }
            Update-List
        }
        catch [System.ArgumentException] {
            # The game may be writing its JSON; retry on the next tick.
        }
        catch { $status.Text = $_.Exception.Message }
    })
    try { Install-Addon }
    catch { $status.Text = $_.Exception.Message }
    $timer.Start()
    try { [void]$window.ShowDialog() }
    finally { $timer.Stop() }
}
catch {
    [void][Windows.MessageBox]::Show($_.Exception.Message, 'BeamNG Modmarkeerder')
    exit 1
}
finally {
    if ($ownsMutex) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}

