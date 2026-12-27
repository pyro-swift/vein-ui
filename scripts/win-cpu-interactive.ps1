param(
    [Alias('PinDir')]
    [string]$Pin = $(Join-Path $env:USERPROFILE 'vein-pin'),
    [switch]$ConfirmOwnedWindow
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Assert-Sha256 {
    param([string]$FilePath, [string]$ExpectedHash)
    $actual = (Get-FileHash -Algorithm SHA256 -Path $FilePath).Hash.ToLowerInvariant()
    if ($actual -ne $ExpectedHash.ToLowerInvariant()) {
        throw "SHA-256 mismatch for ${FilePath}: expected $ExpectedHash got $actual"
    }
}

function Apply-ManifestPatch {
    param([string]$WorkDir, [string]$PatchPrefix)
    $beforeLines = Get-Content -Path "$PatchPrefix.before.sha256"
    foreach ($line in $beforeLines) {
        if ($line -match '^([0-9a-fA-F]{64})\s+(.+)$') {
            Assert-Sha256 -FilePath (Join-Path $WorkDir $Matches[2]) -ExpectedHash $Matches[1]
        }
    }
    Push-Location $WorkDir
    try {
        & git apply --check "$PatchPrefix.patch"
        if ($LASTEXITCODE -ne 0) { throw "git apply --check failed for $PatchPrefix.patch" }
        & git apply "$PatchPrefix.patch"
        if ($LASTEXITCODE -ne 0) { throw "git apply failed for $PatchPrefix.patch" }
    } finally {
        Pop-Location
    }
    $afterLines = Get-Content -Path "$PatchPrefix.after.sha256"
    foreach ($line in $afterLines) {
        if ($line -match '^([0-9a-fA-F]{64})\s+(.+)$') {
            Assert-Sha256 -FilePath (Join-Path $WorkDir $Matches[2]) -ExpectedHash $Matches[1]
        }
    }
}

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Pin = (Resolve-Path $Pin).Path
$BloodExe = Join-Path $Pin 'tc\bin\blood.exe'
$StdStore = Join-Path $Pin 'tc\share\blood\std-store'
$Sysroot = Join-Path $StdStore 'sysroot.k2'
$PinSrc = Join-Path $Pin 'source'

Assert-Sha256 -FilePath $BloodExe -ExpectedHash 'c2126a3dcee206c40d7cc2f692b40ea5d200628b51aa944fc9017a485e36823c'
Assert-Sha256 -FilePath $Sysroot -ExpectedHash 'c7fcd24820b1153a14baca8e3bcf02f985ccaac5381e4766b3aa3bb67ef456dd'

$headSha = (& git -C $PinSrc rev-parse HEAD).Trim()
if ($headSha -ne '0d07ddcf89721ce27cff19f8a346029fc0f28937') {
    throw "Unexpected blood source commit: $headSha"
}

if ($ConfirmOwnedWindow) {
    $sid = (Get-Process -Id $PID).SessionId
    if ($sid -eq 0) {
        throw "Owned window confirmation requires an interactive desktop session; refusing SessionId == 0"
    }
}

$Stage = Join-Path $env:TEMP ("vein-cpu-interactive-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Stage | Out-Null
try {
    $Ws = Join-Path $Stage 'ws'
    $Out = Join-Path $Stage 'out'
    New-Item -ItemType Directory -Path $Ws, $Out | Out-Null

    Copy-Item -Recurse -Path (Join-Path $PinSrc 'pkg') -Destination (Join-Path $Ws 'pkg')
    Copy-Item -Path (Join-Path $PinSrc 'package.blood') -Destination (Join-Path $Ws 'package.blood')

    Apply-ManifestPatch -WorkDir $Ws -PatchPrefix (Join-Path $RepoRoot 'patches\blood-v0.0.22-win-cpu-tracer')
    Apply-ManifestPatch -WorkDir $Ws -PatchPrefix (Join-Path $RepoRoot 'patches\blood-v0.0.22-live-resize')
    Apply-ManifestPatch -WorkDir $Ws -PatchPrefix (Join-Path $RepoRoot 'patches\blood-v0.0.22-win-cpu-interactive')

    New-Item -ItemType Directory -Path (Join-Path $Ws 'fixtures') | Out-Null
    Copy-Item -Recurse -Path (Join-Path $RepoRoot 'fixtures\runner-cpu-owned') -Destination (Join-Path $Ws 'fixtures\runner-cpu-owned')
    Copy-Item -Recurse -Path (Join-Path $RepoRoot 'fixtures\runner-cpu-interactive') -Destination (Join-Path $Ws 'fixtures\runner-cpu-interactive')

    'Workspace { members: ["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/verify","fixtures/runner-cpu-owned","fixtures/runner-cpu-interactive"] }' |
        Set-Content -Path (Join-Path $Ws 'workspace.blood') -Encoding ascii

    $OwnedExe = Join-Path $Out 'runner_cpu_owned.exe'
    $InterExe = Join-Path $Out 'runner_cpu_interactive.exe'
    $BuildCmd = Join-Path $Out 'build.cmd'
    $VcVars = 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat'
    if (-not (Test-Path $VcVars)) {
        $VcVars = 'C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars64.bat'
    }

@"
@echo off
call "$VcVars" >nul || exit /b 1
set "PATH=C:\Program Files\LLVM\bin;$Pin\tc\bin;%PATH%"
set "BLOOD_STD_STORE=$StdStore"
set "BLOOD_NO_VERDICT_CACHE=1"
set "BLOOD_OBJ_CACHE=$Out\obj-cache"
set "BLOOD_PKG_CACHE=$Out\pkg-cache"
cd /d "$Ws"
blood.exe --db "$Out\db" build runner_cpu_owned.main -o "$OwnedExe" || exit /b 1
blood.exe --db "$Out\db" build runner_cpu_interactive.main -o "$InterExe" || exit /b 1
blood.exe --db "$Out\db" test pkg/ui/app/runner_tests.blood pkg/ui/app/runner_internal_tests.blood || exit /b 1
"@ | Set-Content -Path $BuildCmd -Encoding ascii

    & cmd.exe /c $BuildCmd
    if ($LASTEXITCODE -ne 0) { throw "Build or portable runner unit tests failed ($LASTEXITCODE)" }

    function Invoke-CpuExe {
        param([string]$ExePath, [int]$TimeoutMs, [string]$Label)
        $so = Join-Path $Out ($Label.Replace(' ', '_') + '.out.txt')
        $se = Join-Path $Out ($Label.Replace(' ', '_') + '.err.txt')
        $p = Start-Process -FilePath $ExePath -PassThru -NoNewWindow -RedirectStandardOutput $so -RedirectStandardError $se
        $null = $p.Handle
        if (-not $p.WaitForExit($TimeoutMs)) {
            $p.Kill()
            $p.WaitForExit()
            if (Test-Path $so) { Get-Content $so }
            if (Test-Path $se) { Get-Content $se }
            throw "$Label timeout after ${TimeoutMs}ms"
        }
        if (Test-Path $so) { Get-Content $so }
        if (Test-Path $se) { Get-Content $se }
        if ($null -eq $p.ExitCode -or $p.ExitCode -ne 0) {
            throw "$Label failed (exit=$($p.ExitCode))"
        }
    }

    Remove-Item Env:BLOOD_UI_CPU_TRACER -ErrorAction SilentlyContinue
    Remove-Item Env:BLOOD_UI_CPU_INTERACTIVE -ErrorAction SilentlyContinue
    $env:CPU_INTERACTIVE_PHASE = 'stock'
    Invoke-CpuExe -ExePath $InterExe -TimeoutMs 20000 -Label 'Stock capability check'

    if (-not $ConfirmOwnedWindow) {
        Write-Host "Build + stock capability + portable runner tests passed (pass -ConfirmOwnedWindow in a desktop session for live HWND gates)."
        exit 0
    }

    $env:BLOOD_UI_CPU_TRACER = '1'
    Remove-Item Env:BLOOD_UI_CPU_INTERACTIVE -ErrorAction SilentlyContinue
    Remove-Item Env:CPU_INTERACTIVE_PHASE -ErrorAction SilentlyContinue
    Invoke-CpuExe -ExePath $OwnedExe -TimeoutMs 20000 -Label 'runner_cpu_owned negative read-only check'

    $env:CPU_INTERACTIVE_PHASE = 'readonly'
    Invoke-CpuExe -ExePath $InterExe -TimeoutMs 20000 -Label 'runner_cpu_interactive read-only negative guard'

    Remove-Item Env:BLOOD_UI_CPU_TRACER -ErrorAction SilentlyContinue
    $env:BLOOD_UI_CPU_INTERACTIVE = '1'
    $env:CPU_INTERACTIVE_PHASE = 'interactive'
    Invoke-CpuExe -ExePath $InterExe -TimeoutMs 25000 -Label 'runner_cpu_interactive interactive frame-bound input gate'

    Write-Host "ALL Windows interactive CPU authority gates PASSED."
} finally {
    Remove-Item Env:BLOOD_UI_CPU_TRACER -ErrorAction SilentlyContinue
    Remove-Item Env:BLOOD_UI_CPU_INTERACTIVE -ErrorAction SilentlyContinue
    Remove-Item Env:CPU_INTERACTIVE_PHASE -ErrorAction SilentlyContinue
    Remove-Item Env:BLOOD_NO_VERDICT_CACHE -ErrorAction SilentlyContinue
    Remove-Item Env:BLOOD_OBJ_CACHE -ErrorAction SilentlyContinue
    Remove-Item Env:BLOOD_PKG_CACHE -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $Stage
}
