param([switch]$Editor, [switch]$Check)
. "$PSScriptRoot\Environment.ps1"
$engine = 'E:\software\Godot\Godot_v4.7.2-stable_win64.exe'
if (-not $Editor -and -not $Check -and -not (Get-ChildItem "$ClinicRoot\godot\.godot\imported\clinic.glb-*.scn" -ErrorAction SilentlyContinue)) {
    $import = Start-Process $engine -ArgumentList @('--headless','--editor','--import','--quit','--path',"$ClinicRoot\godot") -WindowStyle Hidden -Wait -PassThru
    if ($import.ExitCode -ne 0) { throw 'Godot asset import failed.' }
}
$arguments = @('--path', "$ClinicRoot\godot", '--log-file', "$ClinicRoot\runtime\logs\godot.log")
if ($Editor) { $arguments += '--editor' }
if ($Check) { $arguments += @('--headless','--editor','--import','--quit') }
if ($Check) {
    $process = Start-Process $engine -ArgumentList $arguments -WindowStyle Hidden -Wait -PassThru
} else {
    $process = Start-Process $engine -ArgumentList $arguments -Wait -PassThru
}
exit $process.ExitCode
