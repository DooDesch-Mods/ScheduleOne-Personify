<#
.SYNOPSIS
  Buildings renamed in game 0.4.8 raise no "not in the game" warning in the editor. PASS or FAIL per check.

.DESCRIPTION
  Boots a test slot on game 0.4.8 or later with this checkout's build, Side Hustle and Personnel into the save, waits
  for the world capture, returns to the main menu and opens a throwaway project with one customer whose routine goes
  through "Chemical Plant A", "Cafe", "Boutique Store" and one building that does not exist. Checks the problem list,
  the map points, the step text and the building picker. The project is deleted and the game stopped at the end.
    pwsh -File <Personify checkout>/tests/renamed-buildings.ps1 -Slot mptest4 [-Build <Personnel checkout>] [-NoBoot]
  -NoBoot uses the game already running in the slot (in a loaded save).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$Slot,
    # Further checkouts to build into the slot, e.g. a Personnel worktree.
    [string[]]$Build = @(),
    [int]$Save = 5,
    [switch]$NoBoot
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path "$PSScriptRoot\..").Path
$root = (Resolve-Path "$repo\..").Path
$session = Join-Path $root 'Workspace\tools\session\session.ps1'
$s1 = Join-Path $root 'Workspace\tools\bridge\s1.py'
$app = 'personify-editor'
$project = 'Renamed Check'
$booted = $false

$results = [System.Collections.Generic.List[object]]::new()
function Check([string]$name, [bool]$ok, [string]$detail) {
    $results.Add([pscustomobject]@{ Check = $name; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }) })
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

$slotRoot = [string]((& python (Join-Path $root 'Workspace\tools\slots\slots.py') table | ConvertFrom-Json).$Slot.root)
if (-not $slotRoot) { throw "slot '$Slot' is not in slots.py" }
$logFile = Join-Path $slotRoot 'MelonLoader\Latest.log'
$worldFile = Join-Path $slotRoot 'UserData\Personify\World\world.json'

try {
    if (-not $NoBoot) {
        $builds = (@(Split-Path -Leaf $repo) + $Build) -join ','
        & pwsh -NoProfile -File $session -Slot $Slot -Save $Save -NoApp -Build $builds -Mods 'SideHustle,Personnel'
        if ($LASTEXITCODE -ne 0) { throw "session.ps1 failed with exit code $LASTEXITCODE" }
        $booted = $true
    }

    $game = [regex]::Match((Select-String -Path $logFile -Pattern 'Game Version: (\S+)' | Select-Object -First 1).Line, 'Game Version: (\S+)').Groups[1].Value
    Check 'game is 0.4.8 or later' ($game -match '^0\.4\.(8|9|\d\d)') "game $game"

    # The capture runs after the save is up; a capture of an older game version is taken again.
    $deadline = (Get-Date).AddSeconds(60); $captured = ''
    do {
        if (Test-Path $worldFile) { $captured = [string](Get-Content $worldFile -Raw | ConvertFrom-Json).gameVersion }
        if ($captured -eq $game) { break }
        Start-Sleep -Seconds 3
    } while ((Get-Date) -lt $deadline)
    Check 'world captured on this version' ($captured -eq $game) "world.json is from '$captured'"

    $null = & python (Join-Path $repo 'tests\bridge_call.py') --slot $Slot return_to_menu '{}' --timeout 60000 2>&1
    $menuDeadline = (Get-Date).AddSeconds(90)
    do {
        Start-Sleep -Seconds 3
        $null = @(& python $s1 --slot $Slot run shstart doodesch.personify 2>&1)
        $screen = Eval 'ui.screen'
    } while ($screen -ne 'start' -and $screen -ne 'editor' -and (Get-Date) -lt $menuDeadline)
    Check 'editor open' ($screen -eq 'start' -or $screen -eq 'editor') "ui.screen = $screen"

    $null = Eval "JSON.stringify(call('projects.delete', '$project'))"
    $null = Eval "JSON.stringify(call('projects.create', {name: '$project', author: 'Check'}))"
    $null = Eval "openProject('$project'); 'ok'"
    $null = Eval "JSON.stringify(call('npc.add', {name: 'Moved Check', role: 'customer'}))"
    $steps = "[{type:'stayInBuilding',time:'08:00',duration:120,building:'Chemical Plant A'},{type:'stayInBuilding',time:'10:00',duration:120,building:'Cafe'}," +
             "{type:'stayInBuilding',time:'12:00',duration:120,building:'Boutique Store'},{type:'stayInBuilding',time:'14:00',duration:120,building:'No Such House'}]"
    $null = Eval "openProject('$project'); setActive(npcs()[0].id); write([{path:'schedule',value:$steps}]); setArea('routine'); 'ok'"

    $r = EvalJson "JSON.stringify({missing: st.problems.filter(p=>p.code==='building_missing').map(p=>p.arg), door: st.problems.filter(p=>p.code==='building_no_door').map(p=>p.arg), text: npcs()[0].schedule.map(describeStep), points: npcs()[0].schedule.map(s=>!!stepPoint(s)), kept: npcs()[0].schedule.map(s=>s.building), pick: buildingOptions('Chemical Plant A').filter(o=>o[0]==='Chemical Plant A').map(o=>o[1])})"
    Check 'only the unknown building is missing' ((@($r.missing) -join '|') -eq 'No Such House') "missing: $(@($r.missing) -join ', ')"
    Check 'Boutique Store warns about its door' ((@($r.door) -join '|') -eq 'Boutique Store') "no door: $(@($r.door) -join ', ')"
    Check 'steps show the current names' ((@($r.text)[0..1] -join '|') -eq 'Koyama Chemical Company|The Butter Box') "steps: $(@($r.text) -join ', ')"
    Check 'renamed buildings have a map point' (@($r.points)[0] -and @($r.points)[1] -and -not @($r.points)[3]) "points: $(@($r.points) -join ', ')"
    Check 'the picker offers the current name' ((@($r.pick) -join '|') -eq 'Koyama Chemical Company') "entry: $(@($r.pick) -join ', ')"
    Check 'the pack keeps its own names' ((@($r.kept) -join '|') -eq 'Chemical Plant A|Cafe|Boutique Store|No Such House') "kept: $(@($r.kept) -join ', ')"
    $shot = ((& python $s1 --slot $Slot shot 2>&1 | Out-String).Trim() -split "`n")[-1].Trim()
    Write-Host "[test] shot: $shot"
} finally {
    try { $null = Eval "JSON.stringify(call('projects.delete', '$project'))"; $null = Eval "goStart(); 'ok'" }
    catch { Write-Warning "[test] deleting the throwaway project failed: $_" }
    if ($booted) {
        foreach ($p in @(Get-CimInstance Win32_Process -Filter "Name = 'Schedule I.exe'" |
                 Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($slotRoot, 'OrdinalIgnoreCase') })) {
            Write-Host "[test] stopping pid $($p.ProcessId) in $Slot"
            Stop-Process -Id $p.ProcessId -Force
        }
    }
}

$failed = @($results | Where-Object Result -eq 'FAIL').Count
Write-Host ("[test] {0} of {1} checks passed" -f ($results.Count - $failed), $results.Count)
exit ([int]($failed -gt 0))
