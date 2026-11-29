. "$PSScriptRoot\Environment.ps1"
$target="$ClinicRoot\godot\assets\modular_architecture"
New-Item -ItemType Directory -Force $target | Out-Null
Copy-Item "$ClinicRoot\Clinic_Project\Modular\Exports\Architecture\*.glb" $target
Copy-Item "$ClinicRoot\Clinic_Project\Modular\Validation\architecture_manifest.json" $target
$engine='E:\software\Godot\Godot_v4.7.2-stable_win64.exe'
$p=Start-Process $engine -ArgumentList @('--headless','--editor','--import','--quit','--path',"$ClinicRoot\godot",'--log-file',"$ClinicRoot\runtime\logs\modular-import.log") -WindowStyle Hidden -PassThru -Wait
if($p.ExitCode -ne 0){throw 'Modular asset import failed'}
$p=Start-Process $engine -ArgumentList @('--headless','--path',"$ClinicRoot\godot",'--script','res://tests/modular_assets.gd','--quit-after','1200','--log-file',"$ClinicRoot\runtime\logs\modular-qa.log") -WindowStyle Hidden -PassThru -Wait
if($p.ExitCode -ne 0 -or (Select-String "$ClinicRoot\runtime\logs\modular-qa.log" -Pattern 'ERROR:|FAIL ' -Quiet)){throw 'Modular asset QA failed; inspect runtime/logs/modular-qa.log'}
Get-Content "$ClinicRoot\Clinic_Project\Modular\Validation\godot_assets_qa.txt" -Tail 12
