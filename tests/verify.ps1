$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
$settingsRun = $null
$customRun = $null
$failures = @()
foreach ($scenario in @(
    'actions',
    'release far state',
    'release turn',
    'release far single',
    'release far back',
    'release edge',
    'release edge still',
    'esc',
    'normal',
    'settings',
    'settings ru',
    'settings de',
    'settings edit custom',
    'settings edit clear',
    'settings edit clear cancel',
    'settings edit ru',
    'release defaults fan=paint_bucket axis=-1.256637 slot=2 expect=paint_bucket-false',
    'release defaults fan=paint_bucket axis=-1.256637 slot=2 expect=paint_bucket-false ru',
    'release defaults fan=pencil axis=1.256637 expect=pencil-1-1',
    'release fan=pencil flick expect=pencil-0-1',
    'release fan=pencil overshoot far expect=pencil-1-1',
    'release fan=paint_bucket overshoot slot=2 expect=paint_bucket-false coverage=global',
    'release fan=magic_wand overshoot skip far single slot=2 expect=magic_wand-false',
    'release fan=pencil overshoot skip delay=0 expect=pencil-1-1',
    'release fan=paint_bucket overshoot far back expect=pencil-0-1',
    'release fan=paint_bucket slot=2 inner expect=paint_bucket-true',
    'release fan=move expect=move-true',
    'release fan=eyedropper slot=6 count=6 sweep expect=eyedropper-0-2',
    'release fan=rectangular_marquee count=4 slot=2 sweep expect=rectangular_marquee-1',
    'release fan=rectangular_marquee count=4 slot=3 back expect=pencil-0-1',
    'release fan=eraser row=size=13 count=1 expect=eraser-13',
    'release fan=text slot=1',
    'release fan=slice count=3 slot=1',
    'release fan=paint_bucket slot=2 expect=paint_bucket-false coverage=global far',
    'release fan=paint_bucket slot=1 expect=paint_bucket-true coverage=local',
    'release fan=magic_wand slot=2 expect=magic_wand-false coverage=global',
    'release fan=magic_wand slot=1 expect=magic_wand-true coverage=local',
    'reload',
    'custom-reload'
)) {
    $testArgs = $scenario.Split(' ')
    if ($scenario -eq 'reload') {
        if (!$settingsRun) {throw 'Missing settings to reload'}
        $testArgs += $settingsRun
    }
    if ($scenario -eq 'custom-reload') {
        if (!$customRun) {throw 'Missing second ring to reload'}
        $testArgs = "release fan=pencil axis=1.256637 slot=3 count=3 profile=$customRun expect=pencil-0-7".Split(' ')
    }
    Write-Output $scenario
    $lines = python tests/gui.py @testArgs
    if ($LASTEXITCODE) { $failures += $scenario }
    elseif ($scenario -eq 'settings' -and $lines[0] -match 'build\\(\d+) ') { $settingsRun = $Matches[1] }
    elseif ($scenario -eq 'settings edit custom' -and $lines[0] -match 'build\\(\d+) ') { $customRun = $Matches[1] }
    $lines
}
if ($failures.Count) {throw "Failed tests: $failures"}
