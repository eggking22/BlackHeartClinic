$ErrorActionPreference = 'Stop'
$ClinicRoot = Split-Path $PSScriptRoot -Parent
$env:TEMP = Join-Path $ClinicRoot 'runtime\temp'
$env:TMP = $env:TEMP
$env:APPDATA = Join-Path $ClinicRoot 'runtime\appdata'
$env:LOCALAPPDATA = Join-Path $ClinicRoot 'runtime\localappdata'
$env:BLENDER_USER_RESOURCES = Join-Path $ClinicRoot 'runtime\blender'
$env:COURSIER_CACHE = Join-Path $ClinicRoot 'runtime\coursier'
$env:PYTHONDONTWRITEBYTECODE = '1'
$env:PYTHONPYCACHEPREFIX = Join-Path $ClinicRoot 'runtime\python-cache'
foreach ($location in @($env:TEMP,$env:APPDATA,$env:LOCALAPPDATA,$env:BLENDER_USER_RESOURCES,$env:COURSIER_CACHE)) {
    New-Item -ItemType Directory -Force $location | Out-Null
}
