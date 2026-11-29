param([switch]$AI)
. "$PSScriptRoot\Environment.ps1"
$engine = 'E:\software\Godot\Godot_v4.7.2-stable_win64.exe'
foreach ($test in @('integration','ui_smoke')) {
    $arguments = @('--headless','--path',"$ClinicRoot\godot",'--script',"res://tests/$test.gd")
    if ($AI -and $test -eq 'integration') { $arguments += @('--','--ai') }
    $process = Start-Process $engine -ArgumentList $arguments -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput "$ClinicRoot\runtime\logs\$test.stdout.log" -RedirectStandardError "$ClinicRoot\runtime\logs\$test.stderr.log"
    Get-Content "$ClinicRoot\runtime\logs\$test.stdout.log"
    $errors = Get-Content -Raw "$ClinicRoot\runtime\logs\$test.stderr.log"
    if ($process.ExitCode -ne 0 -or $errors -match 'SCRIPT ERROR|ERROR:') { throw "${test} failed: $errors" }
}
