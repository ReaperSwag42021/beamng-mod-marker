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
        if ($decoded -isnot [pscustomobject]) { throw "Invalid JSON object: $Path" }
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
            Category = if ($mark.category -eq 'work') {'Needs work/update'} else {'Removal list'}
        }
    }
}

function Install-Addon {
    $installed = Join-Path $UserFolder 'mods/modmarkeerder_beamng.zip'
    $addon = Join-Path $PSScriptRoot 'modmarkeerder_beamng.zip'
    if ((Test-Path -LiteralPath $installed) -and (Get-FileHash -LiteralPath $addon).Hash -eq
        (Get-FileHash -LiteralPath $installed).Hash) { return }
    if (@(Get-Game).Count) { throw 'Close BeamNG to install the updated add-on.' }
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
    $count.Text = if ($marks.Count -eq 1) {'1 marked mod'} else {"$($marks.Count) marked mods"}
}

function Minimize-Dashboard {
    if ($autoMinimize.IsChecked -and $window.WindowState -ne 'Minimized') {
        $script:stateBeforeMinimize = $window.WindowState
        $window.WindowState = 'Minimized'
    }
}

function Restore-Dashboard {
    if ($null -ne $script:stateBeforeMinimize -and $window.WindowState -eq 'Minimized') {
        $window.WindowState = $script:stateBeforeMinimize
    }
    $script:stateBeforeMinimize = $null
}

try {
    try { $ownsMutex = $mutex.WaitOne(0) }
    catch [Threading.AbandonedMutexException] { $ownsMutex = $true }
    if (-not $ownsMutex) { throw 'BeamNG Mod Marker is already open.' }
    if (-not (Test-Path -LiteralPath $UserFolder -PathType Container)) {
        throw 'BeamNG user folder was not found. Use -UserFolder to specify its path.'
    }
    $settings = Join-Path $UserFolder 'settings'
    $queue = Join-Path $settings 'modmarkeerder_queue.json'
    $dismissals = Join-Path $settings 'modmarkeerder_dismissals.json'
    $preferencesPath = Join-Path $settings 'modmarkeerder_preferences.json'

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
    $settingsButton = $window.FindName('SettingsButton')
    $settingsMenu = $settingsButton.ContextMenu
    $settingsMenu.PlacementTarget = $settingsButton
    $autoMinimize = $settingsMenu.Items[0]
    $showShortcuts = $settingsMenu.Items[1]
    try { $preferences = Read-Map $preferencesPath }
    catch {
        $preferences = @{}
        $status.Text = 'Settings could not be read. Defaults are active.'
    }
    $autoMinimize.IsChecked = $preferences.autoMinimize -ne $false
    $showShortcuts.IsChecked = $preferences.showShortcuts -ne $false
    $script:signature = $null
    $script:wasRunning = $false
    $script:startingUntil = $null
    $script:stateBeforeMinimize = $null

    $settingsButton.Add_Click({ $settingsMenu.IsOpen = $true })
    $savePreferences = {
        param($item, $eventArgs)
        try {
            [void][IO.Directory]::CreateDirectory($settings)
            Write-Map $preferencesPath @{
                autoMinimize = $autoMinimize.IsChecked
                showShortcuts = $showShortcuts.IsChecked
            }
        }
        catch {
            $item.IsChecked = -not $item.IsChecked
            $status.Text = "Could not save settings. $($_.Exception.Message)"
        }
    }
    $autoMinimize.Add_Click($savePreferences)
    $showShortcuts.Add_Click($savePreferences)

    $list.Add_SelectionChanged({ $remove.IsEnabled = $null -ne $list.SelectedItem })
    $remove.Add_Click({
        $selected = $list.SelectedItem
        if (-not $selected) { return }
        try {
            $map = Read-Map $dismissals
            $map[$selected.Key] = $selected.Id
            Write-Map $dismissals $map
            Update-List
            $status.Text = "Removed the mark for $($selected.Name)."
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
            $status.Text = 'Starting BeamNG. Choose Launch if Steam shows a launch dialog.'
            Minimize-Dashboard
        }
        catch { $status.Text = $_.Exception.Message }
    })

    $timer = [Windows.Threading.DispatcherTimer]::new()
    $timer.Interval = [TimeSpan]::FromMilliseconds(750)
    $timer.Add_Tick({
        try {
            $running = @(Get-Game).Count -gt 0
            if ($running -and -not $script:wasRunning) {
                $script:wasRunning = $true
                if (-not $script:startingUntil) { Minimize-Dashboard }
                $script:startingUntil = $null
                $launch.IsEnabled = $false
                $status.Text = 'BeamNG is running. You can review your marks here during play.'
            } elseif (-not $running -and $script:wasRunning) {
                $script:wasRunning = $false
                $launch.IsEnabled = $true
                $status.Text = 'BeamNG has closed. Your marks are saved here.'
                Restore-Dashboard
            } elseif ($script:startingUntil -and (Get-Date) -ge $script:startingUntil) {
                $script:startingUntil = $null
                $launch.IsEnabled = $true
                $status.Text = 'BeamNG did not start. Try again or launch it through Steam.'
                Restore-Dashboard
            }
            Update-List
        }
        catch [System.ArgumentException] {
            # The game may be writing its JSON; retry on the next tick.
        }
        catch { $status.Text = $_.Exception.Message }
    })
    try { Install-Addon; Update-List }
    catch { $status.Text = $_.Exception.Message }
    $timer.Start()
    try { [void]$window.ShowDialog() }
    finally { $timer.Stop() }
}
catch {
    [void][Windows.MessageBox]::Show($_.Exception.Message, 'BeamNG Mod Marker')
    exit 1
}
finally {
    if ($ownsMutex) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}

