<#
.SYNOPSIS
  The Relations map: the town capture on save load, the map in the editor, and a click that connects. PASS or FAIL per check.

.DESCRIPTION
  Boots a test slot with this checkout's build, Side Hustle and Personnel into save 5, waits for the town capture
  and reads UserData/Personify/World/town.json:
    - town captured: a "[town] captured" log line.
    - NPCs, homes, connections and mugshots in town.json above a floor.
  Then returns to the main menu, opens the editor on a throwaway project with one customer standing next to a
  captured NPC, and on the Relations tab checks:
    - faces and connection lines are drawn, the residents view draws house pins;
    - a click on the neighbour's face (through Sideload's raycast) adds it to the customer's connections.
  Screenshots of both views are printed. The project is deleted and the game stopped at the end.
    pwsh -File <Personify checkout>/tests/relations-map.ps1 [-Slot mptest] [-NoBoot]
  -NoBoot uses the game already running in the slot (in a loaded save).
#>
[CmdletBinding()]
param(
    [ValidateSet('mptest', 'mptest2', 'mptest3', 'mptest4', 'mptest5', 'mptest6')]
    [string]$Slot = 'mptest',
    [switch]$NoBoot
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path "$PSScriptRoot\..").Path
$root = (Resolve-Path "$repo\..").Path
$checkout = Split-Path -Leaf $repo
$session = Join-Path $root 'Workspace\tools\session\session.ps1'
$s1 = Join-Path $root 'Workspace\tools\bridge\s1.py'
$app = 'personify-editor'
$project = 'Relations Check'

$results = [System.Collections.Generic.List[object]]::new()
function Check([string]$name, [bool]$ok, [string]$detail) {
    $results.Add([pscustomobject]@{ Check = $name; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Detail = $detail })
    Write-Host ("{0}  {1}  {2}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $name, $detail)
}
function Eval([string]$js) {
    $out = (& python $s1 --slot $Slot eval $app $js 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -ne 0) { Write-Warning "[test] eval failed ($LASTEXITCODE): $out" }
    return $out
}
function EvalJson([string]$js) {
    $out = Eval $js
    try { return $out | ConvertFrom-Json }
    catch { Write-Warning "[test] eval answer is not JSON: $out"; return $null }
}
function Shot([string]$label) {
    $p = ((& python $s1 --slot $Slot shot 2>&1 | Out-String).Trim() -split "`n")[-1].Trim()
    Write-Host "[test] shot $label`: $p"
}

$slotRoot = [string]((& python (Join-Path $root 'Workspace\tools\slots\slots.py') table | ConvertFrom-Json).$Slot.root)
$gameDir = Join-Path $slotRoot 'Schedule I'
if (-not (Test-Path $gameDir)) { $gameDir = $slotRoot }
$townFile = Join-Path $gameDir 'UserData\Personify\World\town.json'
$logFile = Join-Path $gameDir 'MelonLoader\Latest.log'

function StopSlotGame {
    $procs = @(Get-CimInstance Win32_Process -Filter "Name = 'Schedule I.exe'" |
               Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($slotRoot, 'OrdinalIgnoreCase') })
    foreach ($p in $procs) { Write-Host "[test] stopping pid $($p.ProcessId) in $Slot"; Stop-Process -Id $p.ProcessId -Force }
}

try {
    if (-not $NoBoot) {
        $argv = @('-NoProfile', '-File', $session, '-Slot', $Slot, '-Save', '5', '-NoApp', '-Build', $checkout, '-Mods', 'SideHustle,Personnel')
        Write-Host "[test] session.ps1 $($argv[3..($argv.Count - 1)] -join ' ')"
        & pwsh @argv
        if ($LASTEXITCODE -ne 0) { throw "session.ps1 failed with exit code $LASTEXITCODE" }
    }

    # The capture runs 10 s after the save is up; give it a minute.
    $line = $null
    $deadline = (Get-Date).AddSeconds(90)
    while ((Get-Date) -lt $deadline) {
        $line = Select-String -Path $logFile -Pattern '\[town\] captured' -SimpleMatch:$false -ErrorAction SilentlyContinue | Select-Object -Last 1
        if ($line) { break }
        Start-Sleep -Seconds 3
    }
    Check 'town captured' ([bool]$line) $(if ($line) { $line.Line.Trim() } else { "no [town] captured line in $logFile" })

    $town = $null
    if (Test-Path $townFile) { $town = Get-Content $townFile -Raw | ConvertFrom-Json }
    $n = if ($town) { @($town.npcs).Count } else { 0 }
    $homes = if ($town) { @($town.npcs | Where-Object { $_.home }).Count } else { 0 }
    $links = if ($town) { (@($town.npcs | ForEach-Object { @($_.conns).Count }) | Measure-Object -Sum).Sum } else { 0 }
    $faces = if ($town) { @($town.npcs | Where-Object { $_.face }).Count } else { 0 }
    Check 'town NPCs' ($n -ge 50) "$n NPC(s)"
    Check 'town homes' ($homes -ge 20) "$homes with a home"
    Check 'town connections' ($links -ge 20) "$links connection end(s)"
    Check 'town mugshots' ($faces -ge 30) "$faces mugshot(s)"

    # A captured NPC with a home: the throwaway customer stands at its door, in its region.
    $target = @($town.npcs | Where-Object { $_.home -and $_.region } | Select-Object -First 1)[0]
    Check 'neighbour picked' ([bool]$target) $(if ($target) { "$($target.id) in $($target.home), $($target.region)" } else { 'none' })

    $back = (& python (Join-Path $repo 'tests\bridge_call.py') --slot $Slot return_to_menu '{}' --timeout 60000 2>&1 | Out-String).Trim()
    Write-Host "[test] return_to_menu: $back"
    $menuDeadline = (Get-Date).AddSeconds(90)
    do {
        Start-Sleep -Seconds 3
        $null = @(& python $s1 --slot $Slot run shstart doodesch.personify 2>&1)
        $screen = Eval 'ui.screen'
    } while ($screen -ne 'start' -and $screen -ne 'editor' -and (Get-Date) -lt $menuDeadline)
    Check 'editor open' ($screen -eq 'start' -or $screen -eq 'editor') "ui.screen = $screen"

    $null = Eval "JSON.stringify(call('projects.delete', '$project'))"
    $made = EvalJson "JSON.stringify(call('projects.create', {name: '$project', author: 'Check'}))"
    $null = Eval "openProject('$project'); 'ok'"
    $added = EvalJson "JSON.stringify(call('npc.add', {name: 'Rel Check', role: 'customer'}))"
    Check 'project with a customer' ([bool]$made.ok -and [bool]$added.ok) "folder $($made.folder)"
    $tx = [math]::Round([double]$target.x + 6, 2); $tz = [math]::Round([double]$target.z + 6, 2)
    $null = Eval "openProject('$project'); setActive(npcs()[0].id); write([{path:'spawn.x',value:$tx},{path:'spawn.y',value:1},{path:'spawn.z',value:$tz},{path:'spawn.region',value:'$($target.region)'},{path:'relationships.connections',unset:true}]); 'ok'"

    $null = Eval "setArea('relations'); ui.net.mode='links'; drawMapOverlay(); 'ok'"
    $net = EvalJson "JSON.stringify({pins: mapNodes && mapNodes.pins ? mapNodes.pins.length : -1, edges: mapNodes && mapNodes.town ? mapNodes.town.edges.length : -1, lines: document.querySelectorAll('.nline').length, faces: document.querySelectorAll('.npin img').length})"
    Check 'faces on the map' ($net.pins -ge 50) "$($net.pins) pin(s), $($net.faces) with a mugshot"
    Check 'connection lines' ($net.lines -ge 10) "$($net.lines) line(s) for $($net.edges) connection(s)"
    Shot 'connections'

    $out = (& python $s1 --slot $Slot click $app "#np-$($target.id)" 2>&1 | Out-String).Trim()
    $conns = EvalJson "JSON.stringify(((npcById(st.active)||{}).relationships||{}).connections||[])"
    Check 'click connects' (@($conns) -contains $target.id) "click: $($out -replace '\s+', ' '); connections: $(@($conns) -join ',')"

    $null = Eval "ui.net.mode='homes'; drawMapOverlay(); 'ok'"
    $houses = EvalJson "JSON.stringify({pins: document.querySelectorAll('.hpin').length, max: Math.max.apply(null, (mapNodes.homes||[]).map(h=>h.list.length).concat([0]))})"
    Check 'house pins' ($houses.pins -ge 10) "$($houses.pins) house(s), most residents $($houses.max)"
    $null = Eval "const h=(mapNodes.homes||[]).slice().sort((a,b)=>b.list.length-a.list.length)[0]; if(h){ui.net.home=h.name; ui.net.pinned=true; drawMapOverlay();} 'ok'"
    $pop = EvalJson "JSON.stringify({open: !!homePop, rows: homePop ? homePop.querySelectorAll('.hpr').length : 0})"
    Check 'residents card' ($pop.open -and $pop.rows -ge 1) "$($pop.rows) row(s)"
    Shot 'residents'
} finally {
    try { $null = Eval "closeHomePop(); JSON.stringify(call('projects.delete', '$project'))"; $null = Eval "goStart(); 'ok'" }
    catch { Write-Warning "[test] deleting the throwaway project failed: $_" }
    if (-not $NoBoot) { StopSlotGame }
}

$failed = @($results | Where-Object Result -eq 'FAIL').Count
Write-Host ("[test] {0} of {1} checks passed" -f ($results.Count - $failed), $results.Count)
exit $(if ($failed -eq 0) { 0 } else { 1 })
