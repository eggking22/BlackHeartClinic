. "$PSScriptRoot\Environment.ps1"
$pgBin = 'D:\program files(D)\postgresql\bin'
$env:DB_HOST = '127.0.0.1'
$env:DB_PORT = '55432'
$env:DB_NAME = 'ai_clinic_simulation'
$env:DB_USER = 'db'
$env:DB_PASSWORD = 'root'
$env:HTTP_PORT = '18080'
& "$pgBin\pg_ctl.exe" status -D "$ClinicRoot\runtime\db" *> $null
if ($LASTEXITCODE -ne 0) {
    & "$pgBin\pg_ctl.exe" start -D "$ClinicRoot\runtime\db" -l "$ClinicRoot\runtime\logs\postgres.log" -w
    if ($LASTEXITCODE -ne 0) { throw 'E-drive database failed to start.' }
}
try {
    $health = Invoke-RestMethod -Uri 'http://127.0.0.1:18080/api/health' -TimeoutSec 2
    Write-Output 'Backend is already running on port 18080.'
    exit 0
} catch { }
if (-not (Test-Path "$ClinicRoot\backend\target\scala-3.3.3\classes\app\Main.class")) {
    & "$PSScriptRoot\Build-Backend.ps1"
}
$classpathFile = "$ClinicRoot\backend\target\streams\compile\dependencyClasspath\_global\streams\export"
if (-not (Test-Path $classpathFile)) { throw 'Compile the backend first.' }
$cp = "$ClinicRoot\backend\target\scala-3.3.3\classes;" + (Get-Content -Raw $classpathFile).Trim()
$arguments = @('-Xmx768m', "-Djava.io.tmpdir=$env:TEMP", '-cp', $cp, 'app.Main')
Start-Process -FilePath (Get-Command java).Source -ArgumentList $arguments -WorkingDirectory "$ClinicRoot\backend" -WindowStyle Hidden -RedirectStandardOutput "$ClinicRoot\runtime\logs\backend.stdout.log" -RedirectStandardError "$ClinicRoot\runtime\logs\backend.stderr.log" -PassThru | Select-Object -ExpandProperty Id | Set-Content "$ClinicRoot\runtime\backend.pid"
for ($attempt = 0; $attempt -lt 30; $attempt++) {
    Start-Sleep -Seconds 1
    try { Invoke-RestMethod 'http://127.0.0.1:18080/api/health' -TimeoutSec 1 | Out-Null; Write-Output 'Clinic services ready.'; exit 0 } catch { }
}
throw 'Backend did not become ready. See runtime\logs\backend.stderr.log.'
