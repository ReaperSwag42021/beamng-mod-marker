param([string]$UserFolder = (Join-Path $env:LOCALAPPDATA 'BeamNG/BeamNG.drive/current'))

$ErrorActionPreference = 'Stop'
$mutex = [Threading.Mutex]::new($false, 'Local\BeamNGModmarkeerder')
$ownsMutex = $false

function Get-Game {
    Get-Process -Name 'BeamNG.drive.x64','BeamNG.drive.arm64' -ErrorAction SilentlyContinue
}

function Export-Marks([string]$GameFolder, [string]$DesktopFolder) {
    $queue = Join-Path $GameFolder 'settings/modmarkeerder_queue.json'
    if (-not (Test-Path -LiteralPath $queue)) { return }
    $data = Get-Content -LiteralPath $queue -Raw -Encoding UTF8 | ConvertFrom-Json
    $marks = @($data.PSObject.Properties | ForEach-Object { $_.Value } |
        Where-Object { $_ -and $_.package } | Sort-Object package)
    if ($marks.Count -eq 0) { return }

    $stamp = Get-Date -Format 'yyyy-MM-dd HHmmss-fff'
    $result = Join-Path $DesktopFolder ("BeamNG - gemarkeerde automods $stamp.txt")
    $lines = @(
        'Gemarkeerde BeamNG-automods'
        ('Sessie afgesloten op ' + (Get-Date -Format 'dd-MM-yyyy HH:mm'))
        'Een modpakket kan meerdere voertuigen of uitvoeringen bevatten.'
        ''
    )
    foreach ($mark in $marks) {
        $lines += $mark.name + ' (' + $mark.model + ')'
        $lines += '  Pakket  ' + (Join-Path $GameFolder $mark.package)
        if ($mark.config) { $lines += '  Uitvoering  ' + $mark.config }
        $lines += ''
    }
    [IO.File]::WriteAllLines($result, [string[]]$lines, [Text.UTF8Encoding]::new($true))
    Set-Content -LiteralPath $queue -Encoding ASCII -Value '{}'
    return $result
}

try {
    try { $ownsMutex = $mutex.WaitOne(0) }
    catch [Threading.AbandonedMutexException] { $ownsMutex = $true }
    if (-not $ownsMutex) { throw 'De Modmarkeerder is al gestart.' }
    if (-not (Test-Path -LiteralPath $UserFolder -PathType Container)) {
        throw 'BeamNG-gebruikersmap niet gevonden. Zie Lees mij.txt voor een aangepaste locatie.'
    }
    $desktop = [Environment]::GetFolderPath('DesktopDirectory')
    if (-not $desktop -or -not (Test-Path -LiteralPath $desktop -PathType Container)) {
        throw 'Windows-bureaublad niet gevonden.'
    }

    $installed = Join-Path $UserFolder 'mods/modmarkeerder_beamng.zip'
    $addon = Join-Path $PSScriptRoot 'modmarkeerder_beamng.zip'
    $running = @(Get-Game)
    $installNeeded = -not (Test-Path -LiteralPath $installed) -or
        (Get-FileHash -LiteralPath $addon).Hash -ne (Get-FileHash -LiteralPath $installed).Hash
    if ($installNeeded) {
        if ($running.Count) { throw 'Sluit BeamNG eenmalig om de sneltoets te installeren. Start daarna dit programma opnieuw.' }
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $installed) | Out-Null
        Copy-Item -LiteralPath $addon -Destination $installed -Force
    }
    if (-not $running.Count) {
        Write-Host 'BeamNG wordt gestart via Steam. Kies Starten als de launcher opent.'
        Start-Process 'steam://rungameid/284160'
        $deadline = (Get-Date).AddMinutes(5)
        do {
            Start-Sleep -Seconds 2
            $running = @(Get-Game)
        } until ($running.Count -or (Get-Date) -ge $deadline)
        if (-not $running.Count) { throw 'BeamNG is niet gestart. Start de game zelf en open daarna dit programma opnieuw.' }
    }
    Write-Host 'Actief. Druk in de auto op Ctrl+Alt+F10. Laat dit venster open.'
    while (@(Get-Game).Count) { Start-Sleep -Seconds 2 }
    $report = Export-Marks $UserFolder $desktop
    if ($report) { Write-Host "Lijst opgeslagen: $report" }
    else { Write-Host 'Deze sessie zijn geen automods gemarkeerd.' }
    Start-Sleep -Seconds 3
}
catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    [void](Read-Host 'Druk op Enter om af te sluiten')
    exit 1
}
finally {
    if ($ownsMutex) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}