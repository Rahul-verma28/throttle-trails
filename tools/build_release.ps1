# Builds the signed Play Store bundle: build\ThrottleTrails-release.aab
# The signing key lives outside the project, and its password is only typed here: it is never saved or printed.
param([string]$KeyDir = "$HOME\ThrottleTrailsKey")
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$godot = "D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe"
$keytool = "D:\Tools\jdk-17.0.21+9\bin\keytool.exe"
$key = Join-Path $KeyDir "throttle-trails-upload.jks"
$aab = Join-Path $root "build\ThrottleTrails-release.aab"

function Read-Secret([string]$text) {
    $s = Read-Host $text -AsSecureString
    return [System.Net.NetworkCredential]::new("", $s).Password
}

try {
    if (-not (Test-Path $key)) {
        Write-Host "No signing key yet. Choose a password (6 or more characters, no quotes) and keep it somewhere safe."
        $p1 = Read-Secret "New password"
        $p2 = Read-Secret "Type it again"
        if ($p1 -cne $p2 -or $p1.Length -lt 6) { throw "The passwords don't match or are too short. Nothing was created." }
        New-Item -ItemType Directory -Force $KeyDir | Out-Null
        $env:TT_KEY_PASS = $p1
        & $keytool -genkeypair -keystore $key -alias upload -keyalg RSA -keysize 2048 -validity 10000 `
            -dname "CN=Throttle Trails" -storepass:env TT_KEY_PASS -keypass:env TT_KEY_PASS
        if ($LASTEXITCODE -ne 0) { throw "keytool could not create the key." }
        Write-Host "Key created: $key   Back up this file and its password."
    } else {
        $p1 = Read-Secret "Signing key password"
    }
    $env:TT_KEY_PASS = $p1
    & $keytool -list -keystore $key -alias upload -storepass:env TT_KEY_PASS | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Wrong password." }

    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $key
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = "upload"
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $p1
    $start = Get-Date
    Write-Host "Building. This takes about 5 minutes..."
    $log = Join-Path $root "build\release.log"
    $g = Start-Process $godot -ArgumentList "--headless", "--path", "`"$root`"", "--export-release", "`"Android Release`"", "`"$aab`"" `
        -RedirectStandardOutput $log -RedirectStandardError "$log.err" -NoNewWindow -PassThru
    # Godot can hang after it has written the bundle, so watch the file instead of waiting for the program to end
    $size = -1
    while (((Get-Date) - $start).TotalMinutes -lt 20) {
        Start-Sleep 5
        $f = Get-Item $aab -ErrorAction SilentlyContinue
        if ($f -and $f.LastWriteTime -gt $start) {
            if ($f.Length -eq $size) { break }
            $size = $f.Length
        } elseif ($g.HasExited) { break }
    }
    if (-not $g.HasExited) { Stop-Process -Id $g.Id -Force }
    $f = Get-Item $aab -ErrorAction SilentlyContinue
    if (-not $f -or $f.LastWriteTime -lt $start) { throw "The build failed. See $log" }
    Write-Host ("DONE: {0} ({1:N0} MB)" -f $aab, ($f.Length / 1MB))
}
finally {
    $p1 = $null; $p2 = $null
    Remove-Item Env:TT_KEY_PASS, Env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD, Env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH, Env:GODOT_ANDROID_KEYSTORE_RELEASE_USER -ErrorAction SilentlyContinue
}
