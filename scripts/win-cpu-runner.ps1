# Build in a disposable pinned workspace. Only run on an interactive desktop.
param([string]$Pin=(Join-Path $env:USERPROFILE "vein-pin"),[switch]$ConfirmOwnedWindow)
$RunOwned=$ConfirmOwnedWindow
. "$PSScriptRoot\win-cpu-shell.ps1" -Pin $Pin -StageOnly
New-Item -ItemType Directory -Path "$Ws\fixtures" | Out-Null
Copy-Item -Recurse "$Repo\fixtures\runner-cpu-owned" "$Ws\fixtures\runner-cpu-owned"
'Workspace { members: ["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/verify","fixtures/runner-cpu-owned"] }' | Set-Content "$Ws\workspace.blood" -Encoding ascii
@"
@echo off
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
set "PATH=C:\Program Files\LLVM\bin;$Pin\tc\bin;%PATH%"
set "BLOOD_STD_STORE=$Pin\tc\share\blood\std-store"
cd /d "$Ws"
blood.exe --db "$Out\db" build runner_cpu_owned.main -o "$Out\runner.exe" || exit /b 1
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
} finally {
    $env:BLOOD_UI_CPU_TRACER=$previous
}
