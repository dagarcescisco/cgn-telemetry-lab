param([string]$Session = "")
# Starts the portable PuTTY with the preconfigured sessions of the CGN & Telemetry training lab.
#   no parameter  -> opens PuTTY with the list of saved sessions
#   -Session NAME -> opens that session directly: COLLECTOR | CORE | PE-ACC | PE-A | PE-B | CGN-A1 | CGN-B1 | SUB | INET-SRV
$ErrorActionPreference = "Continue"
$kit   = Split-Path -Parent $PSScriptRoot
$putty = Join-Path $kit "putty"
$exe   = Join-Path $putty "putty.exe"

# Everything that goes wrong is written here AND shown on the screen, and the window waits for Enter, so the error can be read and copied.
$log = Join-Path ([IO.Path]::GetTempPath()) "cgn-lab-start.log"
function Log($m) { try { Add-Content -LiteralPath $log -Value ("{0}  {1}" -f (Get-Date -Format s), $m) } catch { } }
function Fail($m) { Log "FAIL: $m"; Write-Host $m -ForegroundColor Red; Write-Host "Log: $log" -ForegroundColor Yellow; Read-Host "Press Enter to close"; exit 1 }
Log "start; kit=$kit; user=$env:USERNAME; PS=$($PSVersionTable.PSVersion); mode=$($ExecutionContext.SessionState.LanguageMode)"
if ($kit -match '[^A-Za-z0-9 _.\:\-]') { Log "the kit path has special characters (accents, symbols); it is handled, but C:\CGN-Lab is the simplest place" }
if ($ExecutionContext.SessionState.LanguageMode -ne "FullLanguage") { Log "warning: PowerShell is restricted by policy (ConstrainedLanguage); desktop shortcuts may not be created" }
if (-not (Test-Path -LiteralPath $exe)) { Fail "putty.exe not found in $putty`nUnzip the whole kit first (do not run it from inside the ZIP) and make sure the antivirus did not remove putty.exe." }

# Files downloaded from the Internet are blocked by Windows: clear the mark so that PuTTY starts without a prompt.
Get-ChildItem -LiteralPath $kit -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

# 1. Load the sessions into the registry of the current user (no administrator rights needed).
#    The .reg file is copied to a TEMP folder and imported with reg.exe; if the first folder fails (user names with spaces, accents,
#    redirected profiles), the public folder, whose path does not depend on the user name, is tried.
$src = Get-Content -LiteralPath (Join-Path $putty "sessions.reg") -Raw
$loaded = $false
foreach ($dir in @([IO.Path]::GetTempPath(), $env:PUBLIC, $env:ProgramData)) {
    if (-not $dir -or $loaded) { continue }
    try {
        $tmp = Join-Path $dir "cgn-putty-sessions.reg"
        Set-Content -LiteralPath $tmp -Value $src -Encoding Unicode
        $p = Start-Process -FilePath "reg.exe" -ArgumentList @("import", ('"{0}"' -f $tmp)) -Wait -PassThru -WindowStyle Hidden
        Log "reg import from $tmp -> exit $($p.ExitCode)"
        if ($p.ExitCode -eq 0) { $loaded = $true }
        Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
    } catch { Log "reg import from $dir failed: $($_.Exception.Message)" }
}
if (-not $loaded) {
    Write-Host "Could not load the PuTTY sessions. Details are in $log" -ForegroundColor Red
    Read-Host "Press Enter to continue anyway (PuTTY will open without the saved sessions)"
}

# 2. The lab devices are rebuilt between days and get new SSH host keys: forget the old ones so that PuTTY
#    does not raise a "host key changed" alarm.
$hk = "HKCU:\Software\SimonTatham\PuTTY\SshHostKeys"
if (Test-Path $hk) {
    (Get-Item $hk).Property | Where-Object { $_ -match '@22:(198\.18\.128\.3|10\.250\.0\.\d+)$' } |
        ForEach-Object { Remove-ItemProperty -Path $hk -Name $_ -ErrorAction SilentlyContinue }
}

# 3. Warn early if the VPN or the lab is not there.
try {
    $c = New-Object System.Net.Sockets.TcpClient
    $ok = $c.ConnectAsync("198.18.128.3", 22).Wait(3000)
    $c.Close()
} catch { $ok = $false }
Log "collector 198.18.128.3:22 reachable: $ok"
if (-not $ok) {
    Write-Host "The COLLECTOR (198.18.128.3:22) does not answer. Check that the VPN is connected and that the lab of the day is started and booted." -ForegroundColor Yellow
}

# 4. Desktop shortcuts, so that the kit is easy to find (re-created on every run).
try {
    $desk = [Environment]::GetFolderPath("Desktop")
    $sh = New-Object -ComObject WScript.Shell
    $l = $sh.CreateShortcut((Join-Path $desk "CGN Lab - PuTTY.lnk"))
    $l.TargetPath = Join-Path $kit "Start-PuTTY.cmd"; $l.WorkingDirectory = $kit
    $l.IconLocation = "$exe,0"; $l.WindowStyle = 7; $l.Description = "PuTTY sessions of the CGN & Telemetry training lab"; $l.Save()
    $g = $sh.CreateShortcut((Join-Path $desk "CGN Lab - Guides.lnk"))
    $g.TargetPath = Join-Path $kit "guides"; $g.Description = "CGN & Telemetry training guides (PDF)"; $g.Save()
    # one shortcut per device (and the COLLECTOR) in a Desktop folder
    $dev = Join-Path $desk "CGN Lab - Devices"
    New-Item -ItemType Directory -Path $dev -Force | Out-Null
    Get-ChildItem -Path (Join-Path $kit "connect") -Filter *.cmd | ForEach-Object {
        $d = $sh.CreateShortcut((Join-Path $dev ($_.BaseName + ".lnk")))
        $d.TargetPath = $_.FullName; $d.WorkingDirectory = $kit; $d.IconLocation = "$exe,0"; $d.WindowStyle = 7
        $d.Description = "PuTTY session: " + $_.BaseName; $d.Save()
    }
} catch { Log "desktop shortcuts not created: $($_.Exception.Message)" }

# 5. Open the session. The first connection asks to accept the SSH host key: answer Accept.
try {
    if ($Session) { Start-Process -FilePath $exe -ArgumentList @("-load", $Session, "-pw", "cisco") }
    else { Start-Process -FilePath $exe }
    Log "putty started (session '$Session')"
} catch { Fail "PuTTY could not be started: $($_.Exception.Message)`nIf a security product blocks putty.exe from this folder, extract the kit to C:\CGN-Lab and try again." }
