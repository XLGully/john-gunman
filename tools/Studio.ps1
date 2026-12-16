param([ValidateSet('Check','Import','Test','Play','Editor','Blender','BlenderTest')][string]$Action='Check')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$game=Join-Path $repo 'godot'
$engine=if($env:GODOT_BIN){$env:GODOT_BIN}else{Join-Path $HOME 'Desktop\GAMING\Godot_v4.5.1-stable_win64.exe\Godot_v4.5.1-stable_win64.exe'}
$blender=if($env:BLENDER_BIN){$env:BLENDER_BIN}else{'C:\Program Files\Blender Foundation\Blender 5.1\blender.exe'}
$logDir=Join-Path $repo '.local'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
if ($Action -in 'Import','Test') {
    $binary=Join-Path $logDir 'Godot.exe'
    if (!(Test-Path $binary) -or (Get-Item $engine).LastWriteTimeUtc -ne (Get-Item $binary).LastWriteTimeUtc) {
        Copy-Item -LiteralPath $engine -Destination $binary
    }
    New-Item -ItemType File -Path (Join-Path $logDir '_sc_') -Force | Out-Null
    $engine=$binary
}
function Invoke-GameEngine([string[]]$Options){
    & $engine --path $game --log-file (Join-Path $logDir "$Action.log") @Options | Out-Host
    if ($LASTEXITCODE -ne 0){throw "Godot failed ($LASTEXITCODE)"}
}
switch($Action){
 'Check' {& $engine --version; & $blender --version | Select-Object -First 1; git -C $repo status --short --branch --untracked-files=no}
 'Import' {Invoke-GameEngine @('--headless','--import','--recovery-mode')}
 'Test' {Invoke-GameEngine @('--headless','-s','res://tests/smoke_test.gd')
    $log=Get-Content (Join-Path $logDir 'Test.log') -Raw
    if($log -notmatch 'SMOKE TEST: PASS' -or $log -match 'SCRIPT ERROR|Failed to load script|TEST: FAIL'){throw 'Smoke test failed. See .local/Test.log'}}
 'Play' {Invoke-GameEngine @()}
 'Editor' {Invoke-GameEngine @('--editor')}
 'Blender' {& $blender}
 'BlenderTest' {& $blender --background --factory-startup --python-exit-code 1 --python-expr "import bpy; print('Blender Python OK',bpy.app.version_string)"
    if($LASTEXITCODE -ne 0){throw 'Blender test failed'}}
}
