. "$PSScriptRoot\Environment.ps1"
$process = Start-Process 'E:\software\Blender\blender.exe' -ArgumentList @('--background','--factory-startup','--python',"$PSScriptRoot\build_clinic.py") -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput "$ClinicRoot\runtime\logs\blender.stdout.log" -RedirectStandardError "$ClinicRoot\runtime\logs\blender.stderr.log"
if ($process.ExitCode -ne 0) { throw 'Blender asset generation failed. See runtime\logs.' }
