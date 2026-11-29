param([switch]$Preview)
. "$PSScriptRoot\Environment.ps1"
$engine='E:\software\Godot\Godot_v4.7.2-stable_win64.exe'
$import=Join-Path $ClinicRoot 'runtime\logs\pedestrian-import.log'
Start-Process $engine -ArgumentList @('--headless','--editor','--import','--quit','--path',"$ClinicRoot\godot",'--log-file',$import) -WindowStyle Hidden -Wait
foreach($test in @('pedestrian_route_probe','pedestrian_qa')) {
 $log=Join-Path $ClinicRoot "runtime\logs\$test.log"
 $argsList=@('--path',"$ClinicRoot\godot",'--script',"res://tests/$test.gd",'--log-file',$log)
 if(-not $Preview -or $test -eq 'pedestrian_route_probe') {$argsList=@('--headless')+$argsList}
 $p=Start-Process $engine -ArgumentList $argsList -WindowStyle Hidden -Wait -PassThru
 if($p.ExitCode -ne 0 -or (Select-String -LiteralPath $log -Pattern 'ERROR:|FAIL ' -Quiet)){throw "Pedestrian test failed: $log"}
}
Get-Content (Join-Path $ClinicRoot 'Clinic_Project\Characters\Quaternius\qa.txt')
