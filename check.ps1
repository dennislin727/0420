$ErrorActionPreference = "Stop"

$godotExe = "D:\Godot\godot.exe"
if (-not (Test-Path $godotExe)) {
    Write-Error "Godot executable not found: $godotExe"
}

$proc = Start-Process -FilePath $godotExe -ArgumentList @("--path", ".", "--headless", "-s", "res://debug/RunAllChecks.gd") -NoNewWindow -Wait -PassThru
$exitCode = $proc.ExitCode

if ($exitCode -eq 0) {
    Write-Host "[check.ps1] SUCCESS"
} else {
    Write-Error "[check.ps1] FAIL (exit code: $exitCode)"
}
