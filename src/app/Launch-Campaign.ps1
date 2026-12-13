<#
.SYNOPSIS
    Starts the single-player campaign of Battlefield 3, Battlefield 4 or Battlefield Hardline
    through the EA app, without opening Battlelog in a browser.

.DESCRIPTION
    Does the same requests Battlelog's web page does when you click "Play campaign":
      1. asks Battlelog for a fresh one-time login code, using your saved Battlelog session;
      2. asks the EA app (local API on 127.0.0.1:3215) to launch the game with that code;
      3. waits for the game to report that it is in game and brings its window to the front.
    Run Setup.cmd once first to save your Battlelog session.

.PARAMETER Game
    bf3, bf4 or bfh.

.PARAMETER Join
    Optional. A Battlelog server page URL (or just its GUID) to join that multiplayer server
    directly instead of starting the campaign. Experimental; verified on Battlefield Hardline.

.PARAMETER Quiet
    Do not show message boxes on errors (errors are still written to launcher.log).

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File Launch-Campaign.ps1 -Game bfh
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet('bf3', 'bf4', 'bfh')]
    [string]$Game,

    [string]$Join,

    [switch]$Quiet
)

$AppRoot = $PSScriptRoot
. (Join-Path $AppRoot 'lib\Common.ps1')

$G       = $BL_Games[$Game]
$Cfg     = Read-AppConfig
$LogFile = Get-AppPath 'launcher.log'

function Write-Log([string]$Text) {
    try {
        if ((Test-Path $LogFile) -and ((Get-Item $LogFile).Length -gt 256KB)) { Remove-Item $LogFile -Force }
        Add-Content -Path $LogFile -Value ('{0}  [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Game, $Text)
    } catch {}
}

function Stop-WithError([string]$Message) {
    Write-Log "ERROR: $Message"
    if (-not $Quiet) {
        Add-Type -AssemblyName System.Windows.Forms
        [void][System.Windows.Forms.MessageBox]::Show($Message, "$($G.Name) campaign", 'OK', 'Error')
    }
    exit 1
}

function Get-GameProcess {
    foreach ($n in $G.Processes) {
        $p = Get-Process $n -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($p) { return $p }
    }
    return $null
}

Write-Log '--- start ---'

# 1) Saved Battlelog session ------------------------------------------------------------
$sid = Read-SessionId
if (-not $sid) {
    Stop-WithError 'No Battlelog session saved (or it was saved by another Windows user). Run Setup.cmd and paste your beaker.session.id cookie.'
}

# 2) EA app running and signed in ----------------------------------------------------------
if (-not (Test-EaAppRunning)) {
    Write-Log 'EA app not running, starting it'
    if (-not (Start-EaApp $Cfg)) {
        Stop-WithError 'The EA app is not running and could not be found. Open it manually, or set eaDesktopPath in config.json.'
    }
}
if (-not (Wait-EaAppReady 120)) {
    Stop-WithError 'The EA app did not become ready. Make sure it is open and that you are signed in.'
}

$offer = (Get-EaGameOffer $Game).Installed
if (-not $offer) { Stop-WithError "$($G.Name) is not installed, or not ready to play, in the EA app." }
Write-Log "offer: $($offer.offerId)"

# 3) Close leftovers of a previous session of this game ---------------------------------------
foreach ($n in $G.Processes) {
    Get-Process $n -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

# 4) Persona and campaign command line from Battlelog -------------------------------------------
try {
    $persona = Get-BattlelogPersona $Game $sid
    $modeKey = '2'
    if ($Join) { $modeKey = '1' }
    $baseCmd = Get-CampaignCommandLine $Game $sid $modeKey
    if ($Join) {
        $serverGuid = ConvertTo-ServerGuid $Join
        if (-not $serverGuid) { throw 'The -Join value must be a Battlelog server page link or the server GUID.' }
        $server = Get-BattlelogServer $Game $serverGuid $sid
        if ($server.hasPassword) { throw 'That server has a password, which is not supported yet.' }
    }
} catch { Stop-WithError $_.Exception.Message }
Write-Log 'Battlelog session OK'
if ($Join) { Write-Log ('joining server: ' + $server.name) }

# Same command line Battlelog builds. requestStateParams is a small XML element whose
# quotes are escaped as \" so it survives being passed inside a quoted argument.
function New-CampaignCommandLine($Token) {
    if ($Join) {
        $attrs = [ordered]@{ putinsquad = 'true'; gameid = [string]$server.gameId; role = 'soldier'; personaref = $persona.Id; levelmode = 'mp' }
    } else {
        $attrs = [ordered]@{ personaref = $persona.Id; levelmode = 'sp' }
    }
    if ($Token.encryptedToken) { $attrs['logintoken'] = [string]$Token.encryptedToken }   # older games only
    $xml = '<data'
    foreach ($k in $attrs.Keys) {
        $v = ([string]$attrs[$k]).Replace('&', '&amp;').Replace('"', '&quot;').Replace('<', '&lt;').Replace('>', '&gt;')
        $xml += (' {0}=\"{1}\"' -f $k, $v)
    }
    $xml += '></data>'

    $cmd = $baseCmd
    if ($Token.authCode) { $cmd += " $($G.AuthArg) $($Token.authCode)" }
    $state = 'State_ResumeCampaign'
    if ($Join) { $state = 'State_ClaimReservation' }
    $cmd += " -requestState $state -requestStateParams `"" + $xml + '"'
    return $cmd
}

function Invoke-CampaignLaunch {
    # The slot reservation only lasts 60 seconds, so it is made right before the login code and launch.
    if ($Join) {
        try { [void](Request-BattlelogSlot $Game $persona.Id ([string]$server.gameId) $sid) } catch { Stop-WithError $_.Exception.Message }
        Write-Log 'server slot reserved'
    }
    try { $token = Get-BattlelogToken $Game $persona.Id $sid } catch { Stop-WithError $_.Exception.Message }
    if ($token.encryptedToken) { Write-Log 'login code OK (with legacy token)' } else { Write-Log 'login code OK' }
    $cmd  = New-CampaignCommandLine $token
    $path = '/game/launch?offerIds=' + [uri]::EscapeDataString([string]$offer.offerId) + '&cmdParams=' + [uri]::EscapeDataString($cmd)
    return (Invoke-EaApi 'POST' $path 15)
}

# 5) Launch through the EA app -------------------------------------------------------------
$resp = Invoke-CampaignLaunch
Write-Log "EA app: $resp"

# The EA app sometimes keeps an old launch request open after the game closes.
# Restarting it clears that; the login code is single-use, so a new one is requested.
if ($resp -match 'ANOTHER_REQUEST_IS_ACTIVE') {
    if (-not $Cfg.restartEaAppIfBusy) {
        Stop-WithError 'The EA app is stuck on a previous launch request. Restart the EA app and try again.'
    }
    Write-Log 'EA app is stuck on an old request, restarting it'
    if (-not (Restart-EaApp $Cfg)) { Stop-WithError 'The EA app did not come back after restarting it.' }
    $offer = (Get-EaGameOffer $Game).Installed
    if (-not $offer) { Stop-WithError "$($G.Name) is not ready to play in the EA app after restarting it." }
    $resp = Invoke-CampaignLaunch
    Write-Log "EA app (retry): $resp"
}

$launch = ConvertFrom-JsonLoose $resp
if (-not $launch -or -not $launch.statuslink) {
    $why = 'no response'
    if ($launch -and $launch.error) { $why = $launch.error } elseif ($resp) { $why = $resp }
    Stop-WithError "The EA app refused to launch the game: $why"
}

# 6) Follow the launch request until the EA app closes it (Battlelog does this too) ------------------
$status = ''
for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep -Seconds 1
    $s = Invoke-Curl @('-s', '-m', '5', '-H', $OriginHdr, [string]$launch.statuslink)
    if ($s) { $status = $s }
    if ($s -match 'SUCCESS|FAIL|ERROR') { break }
}
Write-Log "launch status: $status"
if ($status -match 'FAIL|ERROR') {
    Stop-WithError "The EA app could not start the game ($status). Check that the game is up to date and starts from the EA app."
}

# 7) Wait until the game reports it is in game -------------------------------------------------
for ($i = 0; $i -lt 60; $i++) {
    Start-Sleep -Seconds 2
    $st = Invoke-Curl @('-s', '-m', '2', '-H', $OriginHdr, "$WebHelper/")
    if ($st -and $st -ne 'null') { Write-Log ('game: ' + ((($st -split "`t") | Where-Object { $_ }) -join ' | ')) }
    if ($st -match 'State_Game\b') { break }
    if ($i -gt 10 -and -not (Get-GameProcess)) { Write-Log 'the game process is gone'; break }
}

# 8) Bring the game window to the front --------------------------------------------------------
# Windows blocks focus stealing; a synthetic Alt key press right before SetForegroundWindow lets it through.
if ($Cfg.focusWindow) {
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public class BLWin {
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
}
"@
    for ($i = 0; $i -lt 30; $i++) {
        $p = $null
        foreach ($n in $G.Processes) {
            $p = Get-Process $n -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
            if ($p) { break }
        }
        if ($p) {
            $h = $p.MainWindowHandle
            if ([BLWin]::IsIconic($h)) { [void][BLWin]::ShowWindow($h, 9) }
            [BLWin]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)   # Alt down
            [BLWin]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)   # Alt up
            [void][BLWin]::SetForegroundWindow($h)
            Write-Log 'game window brought to the front'
            break
        }
        Start-Sleep -Seconds 1
    }
}

# 9) Remember where the game is installed and give existing shortcuts its icon ----------------------
$gp = Get-GameProcess
if ($gp) {
    $exe = $null
    try { $exe = $gp.Path } catch {}
    if ($exe) {
        Save-GameExe $Game $exe
        if (Update-ShortcutIcon $Game $exe) { Write-Log 'desktop shortcut icon updated' }
    }
}

Write-Log '--- done ---'
