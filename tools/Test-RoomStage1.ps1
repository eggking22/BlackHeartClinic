param([switch]$Play, [switch]$Preview)
. "$PSScriptRoot\Environment.ps1"
$engine = 'E:\software\Godot\Godot_v4.7.2-stable_win64.exe'
$assetDir = "$ClinicRoot\godot\assets\room_stage1"
New-Item -ItemType Directory -Force $assetDir | Out-Null
Copy-Item "$ClinicRoot\Clinic_Project\Exports\Room.glb" "$assetDir\Room.glb"
Copy-Item "$ClinicRoot\Clinic_Project\Validation\room_manifest.json" "$assetDir\room_manifest.json"
$import = Start-Process $engine -ArgumentList @('--headless','--editor','--import','--quit','--path',"$ClinicRoot\godot",'--log-file',"$ClinicRoot\runtime\logs\room-import.log") -WindowStyle Hidden -Wait -PassThru
if ($import.ExitCode -ne 0) { throw 'Room import failed' }
$arguments = @('--path',"$ClinicRoot\godot",'--log-file',"$ClinicRoot\runtime\logs\room-qa.log",'res://tests/room_stage1.tscn')
if ($Play) {
    Start-Process $engine -ArgumentList $arguments | Out-Null
} else {
    if ($Preview) { $arguments += @('--quit-after','300','--','--room-preview') }
    else { $arguments += @('--headless','--quit-after','1200','--','--room-qa') }
    $run = Start-Process $engine -ArgumentList $arguments -WindowStyle Hidden -Wait -PassThru
    if ($run.ExitCode -ne 0) { throw 'Room validation failed; inspect runtime/logs/room-qa.log' }
}
