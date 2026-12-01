# SPDX-License-Identifier: GPL-3.0-or-later
# ARBS-W UI2 (CC_TASK_UI2_S2 2-4): offscreen QML tests of the settings view with mock singletons (tests/qml/mock).
# Copies the gui folder and the test files into <ARBS-APEX>\client-w\build-arbs-w-tests\qml\<Name>\ (gui\ + tests\),
# optionally edits rows of the copied SettingsLayout.js, then runs qmltestrunner with QT_QPA_PLATFORM=offscreen.
# No registry, no installation, no network, no device access: StreamingPreferences is a QML mock.
# Usage:
#   run_qml_tests.ps1                                   -> tests\qml\tst_*.qml against app\gui
#   run_qml_tests.ps1 -Name copy1 -Tests tst_layout_generic.qml -LayoutEdit 'arbsgain|tier|"basic"'
#   run_qml_tests.ps1 -Name before -Gui <exported 0.1.2 gui> -Capture -CaptureOut <folder> [-Lang ko]
# -LayoutEdit 'key|field|json-value[;key|field|json-value]' replaces the value of <field> on the row line whose "key" is <key> (one row = one line).
param(
    [string]$Gui = '',
    [string]$Name = 'current',
    [string[]]$Tests = @(),
    [string[]]$LayoutEdit = @(),
    [switch]$Capture,
    [string]$CaptureOut = '',
    [string]$Lang = '',
    [string]$Log = ''
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot                                     # app\arbs\tests
$app = (Resolve-Path (Join-Path $here '..\..')).ProviderPath
$root = (Resolve-Path (Join-Path $app '..\..\..')).ProviderPath   # <ARBS-APEX>
if (-not $Gui) { $Gui = Join-Path $app 'gui' }
$qtBin = Join-Path $root 'toolchain\Qt\6.12.1\msvc2022_64\bin'
$runner = Join-Path $qtBin 'qmltestrunner.exe'
if (-not (Test-Path -LiteralPath $runner)) { throw ('qmltestrunner not found: ' + $runner) }
if ($Name -notmatch '^[A-Za-z0-9._-]+$') { throw 'Name: letters, digits, . _ - only' }

$work = Join-Path $root ('client-w\build-arbs-w-tests\qml\' + $Name)
if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
New-Item -ItemType Directory -Path (Join-Path $work 'gui') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $work 'tests') -Force | Out-Null
Copy-Item -Path (Join-Path $Gui '*') -Destination (Join-Path $work 'gui') -Recurse

# one-line edits of the copied table (CC_TASK_UI2_S2 2-4: "the app still opens with a copy where one row changed")
$layoutFile = Join-Path $work 'gui\SettingsLayout.js'
# several edits: repeat the value or join them with ';' (powershell -File passes one string)
foreach ($e in @($LayoutEdit | ForEach-Object { $_ -split ';' } | Where-Object { $_ })) {
    $p = $e.Split('|', 3)
    if ($p.Count -ne 3) { throw ('LayoutEdit must be key|field|value: ' + $e) }
    $lines = [IO.File]::ReadAllLines($layoutFile, [Text.Encoding]::UTF8)
    $hits = 0
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match ('^\s*\{"key": "' + [regex]::Escape($p[0]) + '",')) {
            $new = [regex]::Replace($lines[$i], ('"' + [regex]::Escape($p[1]) + '": ("[^"]*"|-?[0-9.]+|true|false|null)'),
                                    ('"' + $p[1] + '": ' + $p[2]))
            if ($new -eq $lines[$i]) { throw ('LayoutEdit changed nothing: ' + $e) }
            $lines[$i] = $new
            $hits++
        }
    }
    if ($hits -ne 1) { throw ('LayoutEdit row not found exactly once: ' + $e) }
    [IO.File]::WriteAllLines($layoutFile, $lines, (New-Object Text.UTF8Encoding($false)))
    Write-Output ('[qml-tests] edited copy: ' + $e)
}

if ($Capture) {
    Copy-Item -LiteralPath (Join-Path $here 'qml\capture\tst_capture.qml') -Destination (Join-Path $work 'tests')
} else {
    $src = if ($Tests.Count -gt 0) { $Tests | ForEach-Object { Join-Path $here ('qml\' + $_) } }
           else { Get-ChildItem -LiteralPath (Join-Path $here 'qml') -Filter 'tst_*.qml' | ForEach-Object { $_.FullName } }
    foreach ($f in $src) { Copy-Item -LiteralPath $f -Destination (Join-Path $work 'tests') }
}

$env:PATH = $qtBin + ';' + $env:PATH
$env:QT_QPA_PLATFORM = 'offscreen'
$env:QT_QUICK_CONTROLS_STYLE = 'Material'
$env:QT_QUICK_CONTROLS_MATERIAL_THEME = 'Dark'          # main.cpp forces Dark
$env:QT_QUICK_CONTROLS_MATERIAL_ACCENT = 'Purple'
$env:QT_QUICK_CONTROLS_MATERIAL_VARIANT = 'Dense'
$env:QT_QUICK_CONTROLS_MATERIAL_PRIMARY = '#3F51B5'
$env:QML_DISABLE_DISK_CACHE = '1'
# offscreen platform has no system font database on Windows: point it at the Windows font folder (read only)
if (-not $env:QT_QPA_FONTDIR) { $env:QT_QPA_FONTDIR = Join-Path $env:WINDIR 'Fonts' }

$args2 = @('-import', (Join-Path $here 'qml\mock'), '-input', (Join-Path $work 'tests'))
if ($Lang) { $args2 += @('-translation', (Join-Path $app ('languages\qml_' + $Lang + '.qm'))) }
if (-not $Log) { $Log = Join-Path $work 'qmltestrunner.txt' }
$args2 += @('-o', ($Log + ',txt'))
& $runner @args2 | Out-Null
$rc = $LASTEXITCODE
Get-Content -LiteralPath $Log -Encoding UTF8 | Write-Output
if ($Capture -and $CaptureOut) {
    New-Item -ItemType Directory -Path $CaptureOut -Force | Out-Null
    Get-ChildItem -LiteralPath (Join-Path $work 'tests') -Filter '*.png' | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $CaptureOut ($Name + '-' + $_.Name))
    }
}
Write-Output ('[qml-tests] ' + $Name + ' rc=' + $rc)
exit $rc
