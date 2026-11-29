param([switch]$Play,[switch]$Preview)
. "$PSScriptRoot\Environment.ps1"
$engine='E:\software\Godot\Godot_v4.7.2-stable_win64.exe'
$target="$ClinicRoot\godot\assets\clinic_furniture"
New-Item -ItemType Directory -Force $target | Out-Null
foreach($asset in @('MedicineCabinet','DoctorDesk','DoctorChair','PatientChair')) {
    Copy-Item "$ClinicRoot\Clinic_Project\Exports\$asset.glb" "$target\$asset.glb"
}
Copy-Item "$ClinicRoot\Clinic_Project\Validation\furniture_manifest.json" "$target\furniture_manifest.json"
Copy-Item "$ClinicRoot\Clinic_Project\Exports\Room.glb" "$ClinicRoot\godot\assets\room_stage1\Room.glb"
Copy-Item "$ClinicRoot\Clinic_Project\Validation\room_manifest.json" "$ClinicRoot\godot\assets\room_stage1\room_manifest.json"
$p=Start-Process $engine -ArgumentList @('--headless','--editor','--import','--quit','--path',"$ClinicRoot\godot",'--log-file',"$ClinicRoot\runtime\logs\furniture-import.log") -WindowStyle Hidden -Wait -PassThru
if($p.ExitCode -ne 0){throw 'Furniture import failed'}
$argsList=@('--path',"$ClinicRoot\godot",'--log-file',"$ClinicRoot\runtime\logs\furniture-qa.log",'res://tests/clinic_furniture.tscn')
if($Play){Start-Process $engine -ArgumentList $argsList | Out-Null; return}
if($Preview){$argsList+=@('--quit-after','300','--','--room-preview')}
else{$argsList+=@('--headless','--quit-after','1800','--','--room-qa')}
$p=Start-Process $engine -ArgumentList $argsList -WindowStyle Hidden -Wait -PassThru
if($p.ExitCode -ne 0){throw 'Furniture test failed; see runtime/logs/furniture-qa.log'}
if(-not $Preview -and (Select-String -Path "$ClinicRoot\runtime\logs\furniture-qa.log" -Pattern 'ERROR:|FAIL ' -Quiet)){throw 'Furniture validation reported errors'}
