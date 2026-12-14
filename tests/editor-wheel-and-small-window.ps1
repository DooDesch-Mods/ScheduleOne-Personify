<#
.SYNOPSIS
  Editor lists scroll with the mouse wheel, and the editor lays out in a small window. PASS or FAIL per check.

.DESCRIPTION
  Boots a test slot into the main menu with this checkout's build and Side Hustle, opens the editor on a throwaway
  project with 50 NPCs and checks:
    - the NPC list scrolls down and back up when the wheel turns over a row, the checkbox of a row and the gap
      between rows (Personify#94: a wired row swallowed the notch);
    - the picker dialog list scrolls the same way;
    - after the game window is made 1366 x 768, the editor opens a tall picker and the project menu without a
      Sideload error in the log, and the dialog stays inside the viewport (Personify#84: min above max in Sideload's
      flex layout, "'760' cannot be greater than 660.48").
  The wheel goes through Sideload's `sideloadwheel` probe (real raycast, real IScrollHandler dispatch). The throwaway
  project is deleted and the game stopped at the end.
    pwsh -File <Personify checkout>/tests/editor-wheel-and-small-window.ps1 [-Slot mptest4] [-NoBoot]
  -NoBoot uses the game already running in the slot (at the main menu).
#>
[CmdletBinding()]
param(
    [ValidateSet('mptest', 'mptest2', 'mptest3', 'mptest4', 'mptest5', 'mptest6')]
    [string]$Slot = 'mptest4',
    [switch]$NoBoot
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path "$PSScriptRoot\..").Path
$root = (Resolve-Path "$repo\..").Path
$checkout = Split-Path -Leaf $repo
$session = Join-Path $root 'Workspace\tools\session\session.ps1'
$s1 = Join-Path $root 'Workspace\tools\bridge\s1.py'
$app = 'personify-editor'
$project = 'Scroll Check'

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
function Wheel([int]$notches, [string]$selector) {
    return (& python $s1 --slot $Slot run sideloadwheel $notches $app $selector 2>&1 | Out-String)
}

$slotRoot = [string]((& python (Join-Path $root 'Workspace\tools\slots\slots.py') table | ConvertFrom-Json).$Slot.root)
if (-not $slotRoot) { throw "slots.py table names no root for $Slot" }
$log = Join-Path $slotRoot 'MelonLoader\Latest.log'
if (-not (Test-Path $log)) { $log = Join-Path $slotRoot 'Schedule I\MelonLoader\Latest.log' }

function GamePids {
    return @(Get-CimInstance Win32_Process -Filter "Name = 'Schedule I.exe'" |
             Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($slotRoot, 'OrdinalIgnoreCase') })
}
function StopSlotGame {
    foreach ($p in GamePids) { Write-Host "[test] stopping pid $($p.ProcessId) in $Slot"; Stop-Process -Id $p.ProcessId -Force }
}

# Resizes the slot's game window (a test instance, never the player's) so the client area is $w x $h.
Add-Type -Namespace Win -Name Native -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool SetWindowPos(System.IntPtr h, System.IntPtr a, int x, int y, int w, int hh, uint f);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool GetClientRect(System.IntPtr h, out RECT r);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool GetWindowRect(System.IntPtr h, out RECT r);
[System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
'@
function ResizeClient([int]$w, [int]$h) {
    $pidGame = (GamePids | Select-Object -First 1).ProcessId
    $hwnd = (Get-Process -Id $pidGame).MainWindowHandle
    $c = New-Object Win.Native+RECT; $o = New-Object Win.Native+RECT
    [void][Win.Native]::GetClientRect($hwnd, [ref]$c); [void][Win.Native]::GetWindowRect($hwnd, [ref]$o)
    $padW = ($o.R - $o.L) - ($c.R - $c.L); $padH = ($o.B - $o.T) - ($c.B - $c.T)
    # SWP_NOZORDER | SWP_NOACTIVATE: the window keeps its place in the stack and does not take focus.
    [void][Win.Native]::SetWindowPos($hwnd, [IntPtr]::Zero, 20, 20, $w + $padW, $h + $padH, 0x0014)
}

function ErrorLines([int]$from) {
    $all = @(Get-Content $log)
    return @($all | Select-Object -Skip $from | Where-Object { $_ -match '\[ERROR\].*(Sideload|Personify)|rebuilding the page failed|cannot be greater than' })
}

try {
    if (-not $NoBoot) {
        $argv = @('-NoProfile', '-File', $session, '-Slot', $Slot, '-Save', '0', '-NoApp', '-Build', $checkout, '-Mods', 'SideHustle')
        Write-Host "[test] session.ps1 $($argv[3..($argv.Count - 1)] -join ' ')"
        & pwsh @argv
        if ($LASTEXITCODE -ne 0) { throw "session.ps1 failed with exit code $LASTEXITCODE" }
    }

    $null = @(& python $s1 --slot $Slot run shstart doodesch.personify 2>&1)
    $screen = Eval 'ui.screen'
    Check 'editor open' ($screen -eq 'start' -or $screen -eq 'editor') "ui.screen = $screen"

    $null = Eval "call('projects.delete', '$project'); 'ok'"
    $made = EvalJson "JSON.stringify(call('projects.create', {name: '$project', author: 'Check'}))"
    $null = Eval "openProject('$project'); 'ok'"
    $null = Eval "for (let i = 0; i < 50; i++) call('npc.add', {name: 'Scroll NPC ' + i, role: 'customer'}); 'ok'"
    $null = Eval "openProject('$project'); setActive(npcs()[0].id); renderList(true); 'ok'"
    $state = EvalJson 'JSON.stringify({n: npcs().length, shown: document.querySelectorAll(".nr").length})'
    Check 'project with 50 NPCs' ([bool]$made.ok -and $state.n -eq 50 -and $state.shown -gt 0 -and $state.shown -lt 50) "made=$($made.ok) npcs=$($state.n) rows built=$($state.shown)"

    # ---- Personify#94: the NPC list scrolls with the wheel -----------------------------------------------------
    foreach ($target in @('.nr', '.cbh', '.vlr', '.vlb')) {
        $null = Eval 'npcVl.off = 0; npcVl.draw(); 0'
        $null = Wheel -3 $target
        $down = EvalJson 'JSON.stringify({off: npcVl.off, first: document.querySelector(".nn").textContent})'
        $null = Wheel 3 $target
        $up = EvalJson 'JSON.stringify({off: npcVl.off})'
        Check "NPC list scrolls down over $target" ($down.off -gt 0) "offset 0 -> $($down.off), first row '$($down.first)'"
        Check "NPC list scrolls back up over $target" ($up.off -eq 0) "offset $($down.off) -> $($up.off)"
    }
    $null = Eval 'npcVl.off = 0; npcVl.draw(); 0'
    for ($i = 0; $i -lt 30; $i++) { $null = Wheel -3 '.nr' }
    $end = EvalJson 'JSON.stringify({off: npcVl.off, max: npcVl.items.length, last: Array.from(document.querySelectorAll(".nn")).pop().textContent})'
    Check 'NPC list reaches the end' ($end.last -eq 'Scroll NPC 49') "offset $($end.off) of $($end.max), last row '$($end.last)'"
    Shot 'npc list at the end'

    # The picker dialog uses the same list.
    $null = Eval "pickDialog('Pick', Array.from({length: 60}, (_, i) => ({value: 'v' + i, label: 'Entry ' + i})), {}, () => {}); 0"
    $before = (Eval 'document.querySelector(".pn").textContent')
    $null = Wheel -3 '.pr'
    $after = (Eval 'document.querySelector(".pn").textContent')
    Check 'picker list scrolls over a row' ($before -ne $after) "first row '$before' -> '$after'"
    $null = Eval 'closeDialog(); 0'

    # ---- Personify#84: a small window ---------------------------------------------------------------------------
    $mark = @(Get-Content $log).Count
    ResizeClient 1366 768
    Start-Sleep -Seconds 3
    $view = EvalJson 'JSON.stringify({w: innerWidth, h: innerHeight})'
    Check 'window is 768 high' ($view.h -le 780 -and $view.h -ge 700) "viewport $($view.w) x $($view.h)"
    $null = Eval "pickDialog('Pick', Array.from({length: 60}, (_, i) => ({value: 'v' + i, label: 'Entry ' + i})), {}, () => {}); 0"
    Start-Sleep -Seconds 1
    $dlg = EvalJson 'JSON.stringify((function () { const r = document.querySelector(".dialog").getBoundingClientRect(); return {y: r.y, h: r.height, vh: innerHeight, rows: document.querySelectorAll(".pr").length}; })())'
    Check 'tall picker opens inside the viewport' ($dlg.rows -gt 0 -and $dlg.y -ge 0 -and ($dlg.y + $dlg.h) -le ($dlg.vh + 1)) "dialog y=$($dlg.y) h=$($dlg.h) in a $($dlg.vh) px viewport, $($dlg.rows) rows"
    Shot 'picker at 768'
    $null = Eval 'closeDialog(); 0'
    $null = Eval "projectMenu({stopPropagation(){}}); 0"
    Start-Sleep -Seconds 1
    Shot 'project menu at 768'
    $bad = ErrorLines $mark
    Check 'no Sideload layout error in the log' ($bad.Count -eq 0) $(if ($bad.Count) { ($bad | Select-Object -First 2) -join ' | ' } else { 'no [ERROR] Sideload/Personify line since the resize' })

    $null = Eval "call('projects.delete', '$project'); 'ok'"
} finally {
    StopSlotGame
}

$failed = @($results | Where-Object Result -eq 'FAIL').Count
Write-Host ("[test] {0} of {1} checks passed" -f ($results.Count - $failed), $results.Count)
exit $(if ($failed -eq 0) { 0 } else { 1 })
