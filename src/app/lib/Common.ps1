# Shared helpers for Launch-Campaign.ps1 and Setup.ps1.
# The caller must set $AppRoot (the repository folder) before dot-sourcing this file.

$BL_Base   = 'https://battlelog.battlefield.com'
$BL_UA     = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:133.0) Gecko/20100101 Firefox/133.0'
$EA_Api    = 'http://127.0.0.1:3215'   # EA app local launch API (the one Battlelog uses)
$WebHelper = 'http://127.0.0.1:4219'   # game state reported by the running game
$OriginHdr = 'Origin: https://battlelog.battlefield.com'

# Values taken from Battlelog's own launcher code.
#   GameId        = Battlelog game enum (also used by the gateSection cookie)
#   MasterTitleId = id the EA app uses to list the game's offers
#   AuthArg       = BFH uses -authCode, older games use -AuthCode
#   ExcludeOffers = Community Test Environment offers, never launched
$BL_Games = [ordered]@{
    bf3 = @{ Key = 'bf3'; Name = 'Battlefield 3';        Section = 'bf3'; GameId = 2;    MasterTitleId = '50182'
             Processes = @('bf3');            AuthArg = '-AuthCode'; ExcludeOffers = @()
             NamePattern = '^Battlefield\W*3(\W|$)';           SettingsDir = 'Battlefield 3' }
    bf4 = @{ Key = 'bf4'; Name = 'Battlefield 4';        Section = 'bf4'; GameId = 2048; MasterTitleId = '76889'
             Processes = @('bf4', 'bf4_x86'); AuthArg = '-AuthCode'; ExcludeOffers = @('Origin.OFR.50.0000427')
             NamePattern = '^Battlefield\W*4(\W|$)';           SettingsDir = 'Battlefield 4' }
    bfh = @{ Key = 'bfh'; Name = 'Battlefield Hardline'; Section = 'bfh'; GameId = 8192; MasterTitleId = '182288'
             Processes = @('bfh');            AuthArg = '-authCode'; ExcludeOffers = @('Origin.OFR.50.0000990')
             NamePattern = '^Battlefield\W*Hardline';           SettingsDir = 'BFH' }
}

function Get-AppPath([string]$Name) { return (Join-Path $AppRoot $Name) }

# ---------------------------------------------------------------- config

function Read-AppConfig {
    $cfg = [ordered]@{ focusWindow = $true; restartEaAppIfBusy = $true; checkUpdates = $null; eaDesktopPath = ''; bf3Exe = ''; bf4Exe = ''; bfhExe = '' }
    $p = Get-AppPath 'config.json'
    if (Test-Path $p) {
        try {
            $j = Get-Content $p -Raw | ConvertFrom-Json
            foreach ($k in @($cfg.Keys)) { if ($null -ne $j.$k) { $cfg[$k] = $j.$k } }
        } catch {}
    }
    return $cfg
}

function Save-AppConfig($Cfg) {
    ($Cfg | ConvertTo-Json) | Set-Content -Path (Get-AppPath 'config.json') -Encoding UTF8
}

# ---------------------------------------------------------------- update check

$ReleaseRepo = 'https://github.com/IsidroPenh/battlelog-campaign-launcher'
$ReleaseApi  = 'https://api.github.com/repos/IsidroPenh/battlelog-campaign-launcher/releases/latest'

# The release workflow writes app\version.txt. Running from source there is no such file: no update check.
function Get-AppVersion {
    $f = Get-AppPath 'version.txt'
    if (Test-Path -LiteralPath $f) {
        $v = (Get-Content -LiteralPath $f -Raw).Trim()
        if ($v -match '^\d+\.\d+\.\d+$' -and $v -ne '0.0.0') { return $v }
    }
    return $null
}

# Returns @{ Version; Url } when the GitHub answer describes a newer release than $Current, otherwise $null.
# Only a link back to this project's releases is ever returned, and nothing is downloaded or run.
function Get-NewerRelease([string]$Json, [string]$Current) {
    $j = ConvertFrom-JsonLoose $Json
    if (-not $j -or -not $j.tag_name) { return $null }
    $latest = ([string]$j.tag_name).TrimStart('v')
    if ($latest -notmatch '^\d+\.\d+\.\d+$') { return $null }
    try { if (-not ([version]$latest -gt [version]$Current)) { return $null } } catch { return $null }
    return @{ Version = $latest; Url = "$ReleaseRepo/releases/tag/v$latest" }
}

# ---------------------------------------------------------------- Battlelog session cookie

# Accepts the bare value, "beaker.session.id=VALUE" or a whole Cookie header.
function ConvertTo-SessionId([string]$Raw) {
    if (-not $Raw) { return '' }
    $Raw = $Raw.Trim().Trim('"')
    if ($Raw -match 'beaker\.session\.id\s*=\s*([^;\s]+)') { return $Matches[1] }
    if ($Raw -match '[;=\s]') { return '' }
    return $Raw
}

# Saved with Windows DPAPI: only the same Windows user on the same PC can read it back.
function Save-SessionId([string]$SessionId) {
    $sec = ConvertTo-SecureString -String $SessionId -AsPlainText -Force
    ConvertFrom-SecureString -SecureString $sec | Set-Content -Path (Get-AppPath 'cookie.dat') -Encoding ASCII
}

function Read-SessionId {
    $dat = Get-AppPath 'cookie.dat'
    $txt = Get-AppPath 'battlelog-cookie.txt'   # plain-text alternative for manual setups
    if (Test-Path $dat) {
        try {
            $sec  = ConvertTo-SecureString -String ((Get-Content $dat -Raw).Trim())
            $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
            try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
            finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
        } catch { return $null }
    }
    if (Test-Path $txt) { return (ConvertTo-SessionId (Get-Content $txt -Raw)) }
    return $null
}

# ---------------------------------------------------------------- HTTP helpers (curl.exe ships with Windows 10 1803+)

function Invoke-Curl([string[]]$CurlArgs) {
    $out = & curl.exe @CurlArgs 2>$null
    return (($out | Out-String).Trim())
}

# Parses JSON or JSONP.
function ConvertFrom-JsonLoose([string]$Text) {
    if (-not $Text) { return $null }
    $a = $Text.IndexOf('{')
    $b = $Text.LastIndexOf('}')
    if ($a -lt 0 -or $b -le $a) { return $null }
    try { return ($Text.Substring($a, $b - $a + 1) | ConvertFrom-Json) } catch { return $null }
}

function Invoke-Battlelog([string]$Game, [string]$Path, [string]$SessionId, [string]$PostBody = $null, [string]$Page = 'campaign') {
    $g   = $BL_Games[$Game]
    $ts  = [DateTimeOffset]::Now.ToUnixTimeMilliseconds()
    $url = "$BL_Base/$($g.Section)/$Path"
    if ($url.Contains('?')) { $url += "&_=$ts" } else { $url += "?_=$ts" }
    $cookie = "beaker.session.id=$SessionId; gateSection=$($g.GameId)"
    $a = @('-s', '-m', '20', '-A', $BL_UA, '-b', $cookie,
        '-H', 'X-Requested-With: XMLHttpRequest',
        '-H', 'Accept: application/json, text/javascript, */*; q=0.01',
        '-e', "$BL_Base/$($g.Section)/$Page/")
    if ($PostBody) {
        $a += @('-X', 'POST', '-H', 'Content-Type: application/x-www-form-urlencoded; charset=UTF-8',
                '-H', "Origin: $BL_Base", '--data-raw', $PostBody)
    }
    $raw = Invoke-Curl ($a + $url)
    $json = ConvertFrom-JsonLoose $raw
    return [pscustomobject]@{ Raw = $raw; Json = $json; Ok = [bool]($json -and $json.type -eq 'success') }
}

function Get-BattlelogError($Resp) {
    if (-not $Resp.Json) {
        if (-not $Resp.Raw) { return 'No response from battlelog.battlefield.com. Check your internet connection.' }
        return 'Unexpected response from Battlelog. The saved cookie may have expired: copy a fresh beaker.session.id in Setup.'
    }
    switch ([string]$Resp.Json.message) {
        'gate_redirect'    { return 'Battlelog says you are not signed in: the saved cookie has expired. Copy a fresh beaker.session.id in Setup.' }
        'MISSING_TFA_AUTH' { return 'Battlelog asks for two-factor verification. Sign in to Battlelog in your browser and copy a fresh cookie in Setup.' }
        'INVALID_TOKEN'    { return 'Battlelog could not create a login code (INVALID_TOKEN). Sign in to Battlelog again and copy a fresh cookie in Setup.' }
        'TOKEN_NOT_FOUND'  { return 'Battlelog could not create a login code (TOKEN_NOT_FOUND). Sign in to Battlelog again and copy a fresh cookie in Setup.' }
        default            { return "Battlelog returned an error: $($Resp.Json.message)" }
    }
}

function Get-BattlelogPersona([string]$Game, [string]$SessionId) {
    $r = Invoke-Battlelog $Game 'launcher/playablepersona/' $SessionId
    if (-not $r.Ok -or -not $r.Json.data.personaId) { throw (Get-BattlelogError $r) }
    return [pscustomobject]@{ Id = [string]$r.Json.data.personaId; Name = [string]$r.Json.data.personaName }
}

# Battlelog stores one command line per mode (1 = MP, 2 = SP, 4 = CO-OP) and adds --activate-webhelper.
function Get-CampaignCommandLine([string]$Game, [string]$SessionId, [string]$Mode = '2') {
    $r  = Invoke-Battlelog $Game 'launcher/settings/' $SessionId
    $cl = $null
    if ($r.Ok -and $r.Json.data.commandLine) { $cl = [string]$r.Json.data.commandLine.$Mode }
    if (-not $cl) {
        $cl = '-webMode SP -Origin_NoAppFocus'
        if ($Mode -eq '1') { $cl = '-webMode MP -Origin_NoAppFocus' }
    }
    return "$cl --activate-webhelper"
}

# ---------------------------------------------------------------- Join a server

# Accepts a Battlelog server page URL or just the server GUID.
function ConvertTo-ServerGuid([string]$Text) {
    if ($Text -match '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}') { return $Matches[0].ToLower() }
    return $null
}

# Server details, the same request the "Join" button makes (data.gameId is what the game needs).
function Get-BattlelogServer([string]$Game, [string]$ServerGuid, [string]$SessionId) {
    $r = Invoke-Battlelog $Game "servers/show/pc/$ServerGuid/?json=1&join=true" $SessionId $null 'servers'
    if (-not $r.Json -or -not $r.Json.data -or -not $r.Json.data.gameId) {
        if (-not $r.Json) { throw (Get-BattlelogError $r) }
        throw 'Battlelog does not know that server (it may be offline, or the link is from another game).'
    }
    return $r.Json.data
}

# Reserves a slot on the server for 60 seconds. Battlelog's POST protection token is the first
# 10 characters of the session cookie. Platform 1 = PC, role 1 = soldier.
function Request-BattlelogSlot([string]$Game, [string]$PersonaId, [string]$GameId, [string]$SessionId) {
    $sum  = $SessionId.Substring(0, [Math]::Min(10, $SessionId.Length))
    $path = 'launcher/reserveslotbygameid/1/{0}/{1}/1/{2}/0' -f $PersonaId, $GameId, [guid]::NewGuid().ToString()
    $r = Invoke-Battlelog $Game $path $SessionId "post-check-sum=$sum" 'servers'
    if (-not $r.Ok) {
        if (-not $r.Json) { throw (Get-BattlelogError $r) }
        throw "Battlelog could not reserve a slot on that server ($($r.Json.message)). It may be full or offline."
    }
    return $r.Json.data
}

# One-time login code. Platform 1 = PC.
function Get-BattlelogToken([string]$Game, [string]$PersonaId, [string]$SessionId) {
    $r = Invoke-Battlelog $Game "launcher/token/1/$PersonaId" $SessionId
    if (-not $r.Ok -or -not $r.Json.data) { throw (Get-BattlelogError $r) }
    $d = $r.Json.data
    if (-not $d.authCode -and -not $d.encryptedToken) { throw 'Battlelog did not return a login code.' }
    return $d
}

# ---------------------------------------------------------------- EA app

function Invoke-EaApi([string]$Method, [string]$Path, [int]$Timeout = 10) {
    $a = @('-s', '-m', "$Timeout", '-H', $OriginHdr)
    if ($Method -eq 'POST') { $a += @('-X', 'POST', '-H', 'Content-Length: 0') }
    $a += "$EA_Api$Path"
    return (Invoke-Curl $a)
}

function Test-EaAppRunning { return [bool]((Invoke-EaApi 'GET' '/ping' 2) -match 'pong') }

# Same check Battlelog does: a made-up title answers OFFERS_NOT_FOUND only when signed in.
function Test-EaAppSignedIn { return [bool]((Invoke-EaApi 'GET' '/game/status?masterTitleId=000000' 5) -match 'OFFERS_NOT_FOUND') }

# Same selection as Battlelog: the last BASE_GAME offer that is installed and playable.
function Get-EaGameOffer([string]$Game) {
    $g = $BL_Games[$Game]
    $j = ConvertFrom-JsonLoose (Invoke-EaApi 'GET' "/game/status?masterTitleId=$($g.MasterTitleId)" 10)
    $installed = $null
    $other = $null
    if ($j -and $j.offers) {
        foreach ($o in $j.offers) {
            if ($o.contentType -ne 'BASE_GAME') { continue }
            if ($g.ExcludeOffers -contains $o.offerId) { continue }
            if ($o.state -eq 'INSTALLED' -and $o.playState -ne 'NOT_PLAYABLE') { $installed = $o } else { $other = $o }
        }
    }
    $any = $other
    if ($installed) { $any = $installed }
    return [pscustomobject]@{ Installed = $installed; Any = $any }
}

function Get-EaDesktopPath($Cfg) {
    if ($Cfg -and $Cfg.eaDesktopPath -and (Test-Path $Cfg.eaDesktopPath)) { return [string]$Cfg.eaDesktopPath }
    $p = Get-Process EADesktop -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($p) { try { if ($p.Path) { return $p.Path } } catch {} }
    foreach ($c in @("$env:ProgramFiles\Electronic Arts\EA Desktop\EA Desktop\EADesktop.exe",
                     "${env:ProgramFiles(x86)}\Electronic Arts\EA Desktop\EA Desktop\EADesktop.exe")) {
        if (Test-Path $c) { return $c }
    }
    return $null
}

function Wait-EaAppReady([int]$TimeoutSec = 90) {
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        if ((Test-EaAppRunning) -and (Test-EaAppSignedIn)) { return $true }
        Start-Sleep -Seconds 2
    }
    return $false
}

function Start-EaApp($Cfg) {
    $exe = Get-EaDesktopPath $Cfg
    if (-not $exe) { return $false }
    Start-Process -FilePath $exe
    return $true
}

# EABackgroundService is a Windows service and cannot be stopped without admin rights;
# restarting EADesktop is enough to clear a stuck launch request.
function Restart-EaApp($Cfg) {
    $exe = Get-EaDesktopPath $Cfg
    Get-Process EADesktop -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
    if (-not $exe) { return $false }
    Start-Process -FilePath $exe
    return (Wait-EaAppReady 90)
}

# ---------------------------------------------------------------- game files (only used for shortcut icons and hints)

function Test-GameExePath([string]$Game, [string]$Path) {
    if (-not $Path) { return $false }
    $leaf = [IO.Path]::GetFileNameWithoutExtension($Path)
    return [bool](($BL_Games[$Game].Processes -contains $leaf) -and (Test-Path -LiteralPath $Path -PathType Leaf))
}

# Returns the first <process>.exe found in any of the folders.
function Find-ExeInFolders([string]$Game, $Folders) {
    foreach ($f in $Folders) {
        if (-not $f) { continue }
        $f = ([string]$f).Trim().Trim('"')
        foreach ($n in $BL_Games[$Game].Processes) {
            $c = Join-Path $f "$n.exe"
            if (Test-Path -LiteralPath $c -PathType Leaf) { return $c }
        }
    }
    return $null
}

function Find-GameExe([string]$Game, $Cfg = $null) {
    $g = $BL_Games[$Game]

    # 1) Path remembered from an earlier launch or chosen by the user
    if (-not $Cfg) { $Cfg = Read-AppConfig }
    $saved = [string]$Cfg["$($Game)Exe"]
    if (Test-GameExePath $Game $saved) { return $saved }

    # 2) The game is running right now
    foreach ($n in $g.Processes) {
        $p = Get-Process $n -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($p) { try { if ($p.Path) { return $p.Path } } catch {} }
    }

    # 3) Windows uninstall entries (EA app, Origin and Steam register the game there)
    $folders = @()
    foreach ($root in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
                        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
                        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')) {
        foreach ($k in (Get-ChildItem $root -ErrorAction SilentlyContinue)) {
            $p = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
            if ($p -and $p.DisplayName -and ($p.DisplayName -match $g.NamePattern)) {
                if ($p.InstallLocation) { $folders += $p.InstallLocation }
                if ($p.DisplayIcon) { $folders += (Split-Path (($p.DisplayIcon -split ',')[0].Trim('"')) -ErrorAction SilentlyContinue) }
            }
        }
    }
    $found = Find-ExeInFolders $Game $folders
    if ($found) { return $found }

    # 4) EA / Origin keys
    $folders = @()
    foreach ($root in @('HKLM:\SOFTWARE\WOW6432Node\EA Games', 'HKLM:\SOFTWARE\EA Games')) {
        foreach ($k in (Get-ChildItem $root -ErrorAction SilentlyContinue)) {
            $p = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
            if ($p -and $p.'Install Dir') { $folders += $p.'Install Dir' }
        }
    }
    $found = Find-ExeInFolders $Game $folders
    if ($found) { return $found }

    # 5) Steam libraries
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if ($steam) {
        $libs = @($steam)
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) { $libs += $m.Groups[1].Value.Replace('\\', '\') }
        }
        $folders = @()
        foreach ($lib in $libs) {
            $common = Join-Path $lib 'steamapps\common'
            if (Test-Path $common) { $folders += (Get-ChildItem $common -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }) }
        }
        $found = Find-ExeInFolders $Game $folders
        if ($found) { return $found }
    }
    return $null
}

# Remembers the game exe (re-reading config.json so other options are not overwritten).
function Save-GameExe([string]$Game, [string]$Path) {
    if (-not (Test-GameExePath $Game $Path)) { return }
    $cfg = Read-AppConfig
    if ([string]$cfg["$($Game)Exe"] -eq $Path) { return }
    $cfg["$($Game)Exe"] = $Path
    Save-AppConfig $cfg
}

function Get-AppIcon { return (Get-AppPath 'assets\app.ico') }

function Get-ShortcutPath([string]$Game) {
    return (Join-Path ([Environment]::GetFolderPath('Desktop')) ('{0} Campaign.lnk' -f $BL_Games[$Game].Name))
}

# Gives an existing desktop shortcut the game icon if it has none, or only the generic app icon.
function Update-ShortcutIcon([string]$Game, [string]$Exe) {
    $lnkPath = Get-ShortcutPath $Game
    if (-not (Test-Path -LiteralPath $lnkPath) -or -not $Exe) { return $false }
    try {
        $shell = New-Object -ComObject WScript.Shell
        $lnk = $shell.CreateShortcut($lnkPath)
        $cur = [string]$lnk.IconLocation
        $isGeneric = (-not $cur) -or ($cur -match '^\s*,') -or ($cur -like '*\assets\app.ico*')
        if (-not $isGeneric) { return $false }
        $lnk.IconLocation = "$Exe,0"
        $lnk.Save()
        return $true
    } catch { return $false }
}
