param([string]$BaseUrl = 'http://127.0.0.1:18080')
$ErrorActionPreference = 'Stop'
function Call-Clinic([string]$Service,[string]$Method,$Body) {
    Invoke-RestMethod -Uri "$BaseUrl/api/messages/$Service/requests/${Method}api" -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 30)))
}
function Assert-Clinic([bool]$Condition,[string]$Description) {
    if (-not $Condition) {throw "FAIL $Description"}
    Write-Output "PASS $Description"
}
$testGame = $null
try {
    $testGame = Call-Clinic game startgame @{playerName='家具 HTTP 临时验收'}
    $world = Call-Clinic world loadclinicworld @{gameId=$testGame.id}
    Assert-Clinic ($world.tiles.Count -eq 24) 'first world read succeeds with 24 square metres'
    $catalog = Get-Content -Raw -Encoding UTF8 "$PSScriptRoot/../godot/assets/test_furniture/catalog.json" | ConvertFrom-Json
    $world.furniture = @($catalog | ForEach-Object { @{id=$_.id;x=0;z=0;turn=0;stored=$true} })
    $world = Call-Clinic world saveclinicworld @{gameId=$testGame.id;world=$world}
    $loaded = Call-Clinic game loadgame @{gameId=$testGame.id}
    Assert-Clinic ($loaded.state.furnitureBonus.decoration -eq 0) 'warehouse has no reward'
    $stand = $world.furniture | Where-Object id -eq ReadingStand
    $stand.stored=$false; $stand.x=1; $stand.z=2; $stand.turn=1
    $world = Call-Clinic world saveclinicworld @{gameId=$testGame.id;world=$world}
    $loaded = Call-Clinic game loadgame @{gameId=$testGame.id}
    Assert-Clinic ($loaded.state.furnitureBonus.decoration -eq 2 -and $loaded.state.furnitureBonus.reputation -eq 0.5) 'placed unit provides decoration and reputation'
    Assert-Clinic ($loaded.state.reputation.score -eq $testGame.reputation.score -and $loaded.state.finance.cash -eq $testGame.finance.cash) 'placement preserves base reputation and cash'
    $stand = $world.furniture | Where-Object id -eq ReadingStand
    $stand.stored=$true
    $world = Call-Clinic world saveclinicworld @{gameId=$testGame.id;world=$world}
    $restored = Call-Clinic world loadclinicworld @{gameId=$testGame.id}
    $loaded = Call-Clinic game loadgame @{gameId=$testGame.id}
    Assert-Clinic ($restored.furniture.Count -eq 12 -and ($restored.furniture | Where-Object id -eq ReadingStand).stored) 'twelve units and storage survive HTTP reload'
    Assert-Clinic ($loaded.state.furnitureBonus.decoration -eq 0 -and $loaded.state.furnitureBonus.reputation -eq 0) 'storage revokes all rewards'
    Write-Output 'FURNITURE_HTTP_OK'
} finally {
    if ($null -ne $testGame) {Call-Clinic game deletegame @{gameId=$testGame.id} | Out-Null; Write-Output 'Temporary save removed'}
}
