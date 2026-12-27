# Build in a disposable pinned workspace. Only run on an interactive desktop.
param([string]$Pin=(Join-Path $env:USERPROFILE "vein-pin"),[switch]$ConfirmOwnedWindow)
$ErrorActionPreference="Stop"
if($ConfirmOwnedWindow -and (Get-Process -Id $PID).SessionId -eq 0){
    throw "Owned window confirmation requires an interactive desktop session; no scheduled-task fallback"
}
$RunOwned=$ConfirmOwnedWindow
$Pin=(Resolve-Path $Pin).Path
$Blood=Join-Path $Pin "tc\bin\blood.exe"
$Store=Join-Path $Pin "tc\share\blood\std-store"
if((Get-FileHash $Blood).Hash.ToLowerInvariant() -ne "c2126a3dcee206c40d7cc2f692b40ea5d200628b51aa944fc9017a485e36823c"){throw "compiler pin"}
if((Get-FileHash (Join-Path $Store "sysroot.k2")).Hash.ToLowerInvariant() -ne "c7fcd24820b1153a14baca8e3bcf02f985ccaac5381e4766b3aa3bb67ef456dd"){throw "std pin"}
. "$PSScriptRoot\win-cpu-shell.ps1" -Pin $Pin -StageOnly
$LivePatch=Join-Path $Repo "patches\blood-v0.0.22-live-resize"
Check-Hashes "$LivePatch.before.sha256"
git -C $Ws apply --check "$LivePatch.patch";if($LASTEXITCODE){throw "live-resize patch check"}
git -C $Ws apply "$LivePatch.patch";if($LASTEXITCODE){throw "live-resize patch apply"}
Check-Hashes "$LivePatch.after.sha256"
New-Item -ItemType Directory -Path "$Ws\fixtures" | Out-Null
Copy-Item -Recurse "$Repo\fixtures\runner-cpu-owned" "$Ws\fixtures\runner-cpu-owned"
Copy-Item -Recurse "$Repo\fixtures\runner-cpu-live-resize" "$Ws\fixtures\runner-cpu-live-resize"
'Workspace { members: ["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/verify","fixtures/runner-cpu-owned","fixtures/runner-cpu-live-resize"] }' | Set-Content "$Ws\workspace.blood" -Encoding ascii
@"
@echo off
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
set "PATH=C:\Program Files\LLVM\bin;$Pin\tc\bin;%PATH%"
set "BLOOD_STD_STORE=$Store"
set "BLOOD_NO_VERDICT_CACHE=1"
set "BLOOD_OBJ_CACHE=$Out\obj-cache"
set "BLOOD_PKG_CACHE=$Out\pkg-cache"
cd /d "$Ws"
blood.exe --db "$Out\db" build runner_cpu_owned.main -o "$Out\runner.exe" || exit /b 1
blood.exe --db "$Out\db" build runner_cpu_live_resize.main -o "$Out\runner-live-resize.exe" || exit /b 1
"@ | Set-Content "$Out\build.cmd" -Encoding ascii
cmd.exe /c "$Out\build.cmd"
if($LASTEXITCODE){throw "Runner build failed"}
if(!$RunOwned){return}
$previous=$env:BLOOD_UI_CPU_TRACER
try {
    $env:BLOOD_UI_CPU_TRACER='1'
    $runner=Start-Process "$Out\runner.exe" -PassThru -RedirectStandardError "$Out\result.txt"
    if(!$runner.WaitForExit(20000)){$runner.Kill();$runner.WaitForExit();throw "Runner timeout"}
    Get-Content "$Out\result.txt"
    if($runner.ExitCode -ne 0){throw "Runner exit $($runner.ExitCode)"}
    $lr=Start-Process "$Out\runner-live-resize.exe" -PassThru -RedirectStandardError "$Out\result-live-resize.txt"
    if(!$lr.WaitForExit(30000)){$lr.Kill();$lr.WaitForExit();throw "LiveResize Runner timeout"}
    Get-Content "$Out\result-live-resize.txt"
    if($lr.ExitCode -ne 0){throw "LiveResize Runner exit $($lr.ExitCode)"}
} finally {
    $env:BLOOD_UI_CPU_TRACER=$previous
}
