param([switch]$Test, [string]$TestOnly = '')
. "$PSScriptRoot\Environment.ps1"
$arguments = @('-Xmx1536m', "-Djava.io.tmpdir=$env:TEMP", "-Dsbt.boot.directory=$ClinicRoot\runtime\sbt\boot", "-Dsbt.global.base=$ClinicRoot\runtime\sbt\global", "-Dsbt.ivy.home=$ClinicRoot\runtime\ivy", '-Dsbt.supershell=false', '-jar', "$PSScriptRoot\sbt-launch.jar")
$arguments += $(if ($TestOnly) { "testOnly $TestOnly" } elseif ($Test) { 'test' } else { 'compile' })
Push-Location "$ClinicRoot\backend"
try { & java @arguments; if ($LASTEXITCODE -ne 0) { throw 'Backend build failed' } } finally { Pop-Location }
