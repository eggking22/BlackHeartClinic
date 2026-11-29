. "$PSScriptRoot\Environment.ps1"
# Oracle's javapath shim may launch a child JVM with a different PID.
# Match both the project classpath and the exact application entry point.
Get-CimInstance Win32_Process -Filter "Name='java.exe'" | Where-Object {
    $_.CommandLine -and $_.CommandLine.Replace('/','\').Contains("$ClinicRoot\backend\target\") -and $_.CommandLine -match '\bapp\.Main\s*$'
} | ForEach-Object {
    $backendProcess = Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue
    if ($backendProcess) { $backendProcess | Stop-Process -ErrorAction SilentlyContinue }
}
$pgCtl = 'D:\program files(D)\postgresql\bin\pg_ctl.exe'
& $pgCtl status -D "$ClinicRoot\runtime\db" *> $null
if ($LASTEXITCODE -eq 0) {
    & $pgCtl stop -D "$ClinicRoot\runtime\db" -m fast -w
    if ($LASTEXITCODE -ne 0) { throw 'Could not stop the E-drive database.' }
}
Write-Output 'Clinic services stopped.'
exit 0
