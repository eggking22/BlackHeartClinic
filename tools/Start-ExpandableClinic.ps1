. (Join-Path $PSScriptRoot 'Environment.ps1')
$engine='E:\software\Godot\Godot_v4.7.2-stable_win64.exe'
Start-Process $engine -ArgumentList @('--path',"$ClinicRoot\godot",'res://world/clinic_expansion.tscn')
