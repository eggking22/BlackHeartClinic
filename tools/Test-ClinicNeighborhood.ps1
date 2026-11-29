param([switch]$Play,[switch]$Preview,[switch]$InputQA)
. "$PSScriptRoot\Environment.ps1"
$engine='E:\software\Godot\Godot_v4.7.2-stable_win64.exe'
$target=Join-Path $ClinicRoot 'godot\assets\neighborhood'
New-Item -ItemType Directory -Force $target | Out-Null
$inputs=@(
    @('Clinic_Project\Neighborhood\Exports\Clinic_Neighborhood_Reference.glb','Clinic_Neighborhood.glb'),
    @('Clinic_Project\Neighborhood\Exports\sky_environment.json','sky_environment.json'),
    @('Clinic_Project\Neighborhood\Validation\neighborhood_manifest.json','neighborhood_manifest.json'),
    @('Clinic_Project\Integration\Validation\integration_manifest.json','integration_manifest.json'),
    @('Clinic_Project\Street\Validation\props_manifest.json','props_manifest.json'),
    @('Clinic_Project\Street\Validation\shops_manifest.json','shops_manifest.json')
)
foreach($item in $inputs){Copy-Item -LiteralPath (Join-Path $ClinicRoot $item[0]) -Destination (Join-Path $target $item[1]) -Force}
$importLog=Join-Path $ClinicRoot 'runtime\logs\neighborhood-import.log'
$p=Start-Process $engine -ArgumentList @('--headless','--editor','--import','--quit','--path',"$ClinicRoot\godot",'--log-file',$importLog) -WindowStyle Hidden -PassThru -Wait
if($p.ExitCode -ne 0 -or (Select-String -LiteralPath $importLog -Pattern 'SCRIPT ERROR:|Parse Error:' -Quiet)){throw 'Neighborhood import/script parse failed; inspect neighborhood-import.log'}
$logName=if($Preview){'neighborhood-preview.log'}elseif($InputQA){'neighborhood-input.log'}else{'neighborhood-godot.log'}
$runLog=Join-Path $ClinicRoot "runtime\logs\$logName"
$argsList=@('--path',"$ClinicRoot\godot",'--log-file',$runLog,'res://tests/clinic_neighborhood.tscn')
if($Play){Start-Process $engine -ArgumentList $argsList | Out-Null;return}
if($InputQA){$argsList+=@('--quit-after','2400','--','--neighborhood-input-qa')}
elseif($Preview){$argsList+=@('--quit-after','600','--','--neighborhood-preview')}
else{$argsList+=@('--headless','--fixed-fps','60','--quit-after','15000','--','--neighborhood-qa')}
$p=Start-Process $engine -ArgumentList $argsList -WindowStyle Hidden -PassThru -Wait
if($p.ExitCode -ne 0 -or (Select-String -LiteralPath $runLog -Pattern 'SCRIPT ERROR:|ERROR:|FAIL ' -Quiet)){throw "Neighborhood check failed; inspect $runLog"}
if($InputQA){
    if(-not (Select-String -LiteralPath $runLog -Pattern 'NEIGHBORHOOD_INPUT_QA_COMPLETE.*failures=0' -Quiet)){throw 'Window input test did not complete'}
}elseif($Preview){
    if((Select-String -LiteralPath $runLog -Pattern 'PREVIEW_SAVED').Count -ne 8){throw 'Not all game previews were saved'}
}elseif(-not (Select-String -LiteralPath $runLog -Pattern 'NEIGHBORHOOD_QA_COMPLETE.*failures=0' -Quiet)){throw 'QA did not finish successfully'}
