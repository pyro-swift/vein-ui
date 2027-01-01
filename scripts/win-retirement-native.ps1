# Network-free Windows #122/#126 Native Retirement & WinStrictSession Gate
param(
    [string]$Pin = (Join-Path $env:USERPROFILE "vein-pin"),
    [string]$Work = ""
)

$ErrorActionPreference = "Stop"
$Repo = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$PinDir = (Resolve-Path $Pin).Path

$ExpectedSource = "0d07ddcf89721ce27cff19f8a346029fc0f28937"
$ExpectedUiTree = "7111e3714d6d4dee768ee731dde412490493e1c9"
$BloodExe = Join-Path $PinDir "tc\bin\blood.exe"
$StdStore = Join-Path $PinDir "tc\share\blood\std-store"
$PinSource = Join-Path $PinDir "source"
$ClangExe = "C:\Program Files\LLVM\bin\clang.exe"
$VcVars = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat"

if (-not (Test-Path $BloodExe)) { throw "Missing blood.exe at $BloodExe" }
if (-not (Test-Path $StdStore)) { throw "Missing std-store at $StdStore" }
if (-not (Test-Path $PinSource)) { throw "Missing pin source at $PinSource" }
if (-not (Test-Path $ClangExe)) { throw "Missing clang.exe at $ClangExe" }
if (-not (Test-Path $VcVars)) { throw "Missing vcvars64.bat at $VcVars" }

$HeadSha = (git -C $PinSource rev-parse HEAD).Trim()
if ($HeadSha -ne $ExpectedSource) { throw "Pin source HEAD $HeadSha != $ExpectedSource" }
$UiTreeSha = (git -C $PinSource rev-parse "$ExpectedSource`:pkg/ui").Trim()
if ($UiTreeSha -ne $ExpectedUiTree) { throw "Pin pkg/ui tree $UiTreeSha != $ExpectedUiTree" }

$WorkRoot = if (-not [string]::IsNullOrWhiteSpace($Work)) { Join-Path $Work "build" } else { Join-Path ([IO.Path]::GetTempPath()) "vein-win-retirement" }
New-Item -ItemType Directory -Force -Path $WorkRoot | Out-Null
$Stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$Out = Join-Path $WorkRoot ("win-retirement-$Stamp-" + [guid]::NewGuid().ToString("N"))
$Ws = Join-Path $Out "ws"
New-Item -ItemType Directory -Force -Path $Ws | Out-Null
Write-Host "Evidence directory: $Out"

$SrcTar = Join-Path $Out "src.tar"
git -C $PinSource archive --format=tar -o $SrcTar $ExpectedSource pkg/ui pkg/abi pkg/verify
if ($LASTEXITCODE -ne 0) { throw "git archive failed" }
tar -xf $SrcTar -C $Ws
if ($LASTEXITCODE -ne 0) { throw "tar extract failed" }
Remove-Item -Force $SrcTar

function Apply-VerifiedPatch {
    param([string]$PatchName)
    $BeforeFile = Join-Path $Repo "patches\blood-v0.0.22-$PatchName.before.sha256"
    $AfterFile = Join-Path $Repo "patches\blood-v0.0.22-$PatchName.after.sha256"
    $PatchFile = Join-Path $Repo "patches\blood-v0.0.22-$PatchName.patch"

    foreach ($line in (Get-Content $BeforeFile)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $parts = $line.Trim() -split '\s+', 2
        $want = $parts[0].ToLowerInvariant()
        $rel = $parts[1] -replace '/', '\'
        $got = (Get-FileHash -Algorithm SHA256 (Join-Path $Ws $rel)).Hash.ToLowerInvariant()
        if ($got -ne $want) { throw "Before-SHA mismatch on $rel ($PatchName): $got != $want" }
    }
    git -C $Ws apply --check $PatchFile
    if ($LASTEXITCODE -ne 0) { throw "git apply --check failed for $PatchName" }
    git -C $Ws apply $PatchFile
    if ($LASTEXITCODE -ne 0) { throw "git apply failed for $PatchName" }
    foreach ($line in (Get-Content $AfterFile)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $parts = $line.Trim() -split '\s+', 2
        $want = $parts[0].ToLowerInvariant()
        $rel = $parts[1] -replace '/', '\'
        $got = (Get-FileHash -Algorithm SHA256 (Join-Path $Ws $rel)).Hash.ToLowerInvariant()
        if ($got -ne $want) { throw "After-SHA mismatch on $rel ($PatchName): $got != $want" }
    }
    Write-Host "Staged patch $PatchName cleanly."
}

$PreviousCeiling = $env:GIT_CEILING_DIRECTORIES
try {
    $env:GIT_CEILING_DIRECTORIES = (Resolve-Path $WorkRoot).Path
    foreach ($p in @("flow", "anchors", "planned-grid", "composite", "environment", "wheel-residual", "live-resize", "win-host", "win-present-witness", "win-uia-ime", "win-input-authority")) {
        Apply-VerifiedPatch -PatchName $p
    }
} finally {
    $env:GIT_CEILING_DIRECTORIES = $PreviousCeiling
}

$EnginePin = "d9ca396dce89a8abe72f283d24856e9f27085314"
git -C $Repo archive --format=tar -o $SrcTar $EnginePin engine
if ($LASTEXITCODE -ne 0) { throw "engine archive failed" }
tar -xf $SrcTar -C $Ws
if ($LASTEXITCODE -ne 0) { throw "engine extraction failed" }
Set-Content -Encoding ascii -Path (Join-Path $Out "engine-revision.txt") -Value $EnginePin
Copy-Item -Recurse -Force (Join-Path $Repo "host_win") (Join-Path $Ws "host_win")
New-Item -ItemType Directory -Force -Path (Join-Path $Ws "fixtures") | Out-Null
$NativeTests = Join-Path $Ws "fixtures\win-host"
New-Item -ItemType Directory -Force -Path $NativeTests | Out-Null
foreach ($Kind in @("fault", "release", "frame", "shell")) {
    Copy-Item -LiteralPath (Join-Path $Repo "fixtures\win-host\retirement_native_${Kind}_test.c") -Destination $NativeTests
}
Copy-Item -Recurse -Force (Join-Path $Repo "fixtures\win-strict-session") (Join-Path $Ws "fixtures\win-strict-session")

# Enable the 4 diagnostic macros strictly in this scratch workspace's pkg/ui/package.blood
# for compiling vein_win_strict_session.main (never in tracked repo patches).
$UiPkgPath = Join-Path $Ws "pkg\ui\package.blood"
$UiPkg = [System.IO.File]::ReadAllText($UiPkgPath)
if ([regex]::Matches($UiPkg, [regex]::Escape('"-DCOBJMACROS"]')).Count -ne 1) {
    throw "Unexpected Windows compiler flags in pinned package"
}
$UiPkg = $UiPkg.Replace('"-DCOBJMACROS"]', '"-DCOBJMACROS", "-DUI_WIN_TEST", "-DUI_WIN_RETIREMENT_HEADLESS_TEST", "-DUI_WIN_RETIREMENT_FAULT_TEST", "-DUI_WIN_RETIREMENT_SHELL_TEST"]')
$Utf8NoBom = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($UiPkgPath, $UiPkg, $Utf8NoBom)

$WorkspaceBlood = @'
Workspace { members: ["pkg/ui", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/abi", "pkg/verify", "engine", "host_win", "fixtures/win-strict-session"] }
'@
[System.IO.File]::WriteAllText((Join-Path $Ws "workspace.blood"), $WorkspaceBlood, $Utf8NoBom)

$FaultExe = Join-Path $Out "retirement_native_fault_test.exe"
$ReleaseExe = Join-Path $Out "retirement_native_release_test.exe"
$FrameExe = Join-Path $Out "retirement_native_frame_test.exe"
$ShellExe = Join-Path $Out "retirement_native_shell_test.exe"
$StrictBloodExe = Join-Path $Out "vein_win_strict_session.exe"
$ObjCache = Join-Path $Out "obj-cache"
$PkgCache = Join-Path $Out "pkg-cache"

$BuildCmd = Join-Path $Out "build_retirement.cmd"
$BuildCmdBody = @"
@echo off
call "$VcVars" >nul 2>&1
set "PATH=C:\Program Files\LLVM\bin;$PinDir\tc\bin;%PATH%"
set "BLOOD_STD_STORE=$StdStore"
set "BLOOD_OBJ_CACHE=$ObjCache"
set "BLOOD_PKG_CACHE=$PkgCache"
set "BLOOD_NO_VERDICT_CACHE=1"
cd /d "$Ws"

echo === Compile retirement_native_fault_test.exe ===
clang.exe -std=c23 -O1 -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE -DCOBJMACROS -DUI_WIN_TEST -DUI_WIN_RETIREMENT_HEADLESS_TEST -DUI_WIN_RETIREMENT_FAULT_TEST --target=x86_64-pc-windows-msvc -Ipkg/ui -Ipkg/ui/win -Ipkg/ui/mac fixtures/win-host/retirement_native_fault_test.c pkg/ui/win/text_win.c -ld3d12 -ldxgi -ldwrite -lole32 -ldxguid -luser32 -lgdi32 -o "$FaultExe" || exit /b 1

echo === Compile retirement_native_release_test.exe ===
clang.exe -std=c23 -O1 -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE -DCOBJMACROS -DUI_WIN_TEST -DUI_WIN_RETIREMENT_HEADLESS_TEST -DUI_WIN_RETIREMENT_FAULT_TEST --target=x86_64-pc-windows-msvc -Ipkg/ui -Ipkg/ui/win -Ipkg/ui/mac fixtures/win-host/retirement_native_release_test.c pkg/ui/win/text_win.c -ld3d12 -ldxgi -ldwrite -lole32 -ldxguid -luser32 -lgdi32 -o "$ReleaseExe" || exit /b 1

echo === Compile retirement_native_frame_test.exe ===
clang.exe -std=c23 -O1 -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE -DCOBJMACROS -DUI_WIN_TEST -DUI_WIN_RETIREMENT_HEADLESS_TEST -DUI_WIN_RETIREMENT_FAULT_TEST -DUI_WIN_RETIREMENT_SHELL_TEST --target=x86_64-pc-windows-msvc -Ipkg/ui -Ipkg/ui/win -Ipkg/ui/mac fixtures/win-host/retirement_native_frame_test.c pkg/ui/win/shell_win.c pkg/ui/win/d3d12_win.c pkg/ui/win/text_win.c pkg/ui/win/uia_win.c -ld3d12 -ldxgi -ldcomp -ldwrite -limm32 -lole32 -loleaut32 -ldwmapi -ldxguid -luuid -luser32 -lgdi32 -o "$FrameExe" || exit /b 1

echo === Compile retirement_native_shell_test.exe ===
clang.exe -std=c23 -O1 -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE -DCOBJMACROS -DUI_WIN_TEST -DUI_WIN_RETIREMENT_HEADLESS_TEST -DUI_WIN_RETIREMENT_FAULT_TEST -DUI_WIN_RETIREMENT_SHELL_TEST --target=x86_64-pc-windows-msvc -Ipkg/ui -Ipkg/ui/win -Ipkg/ui/mac fixtures/win-host/retirement_native_shell_test.c pkg/ui/win/shell_win.c pkg/ui/win/d3d12_win.c pkg/ui/win/text_win.c pkg/ui/win/uia_win.c -ld3d12 -ldxgi -ldcomp -ldwrite -limm32 -lole32 -loleaut32 -ldwmapi -ldxguid -luuid -luser32 -lgdi32 -o "$ShellExe" || exit /b 1

echo === Blood build vein_win_strict_session.main ===
blood.exe build vein_win_strict_session.main -o "$StrictBloodExe" || exit /b 1
"@
[System.IO.File]::WriteAllText($BuildCmd, $BuildCmdBody, $Utf8NoBom)

cmd.exe /c $BuildCmd
if ($LASTEXITCODE -ne 0) { throw "Build failed (exit=$LASTEXITCODE)" }

Write-Host "=== Run Headless WARP Fault & Release Tests ==="
$env:BLOOD_UI_FORCE_WARP = "1"
& $FaultExe
if ($LASTEXITCODE -ne 0) { throw "retirement_native_fault_test.exe failed ($LASTEXITCODE)" }
& $ReleaseExe
if ($LASTEXITCODE -ne 0) { throw "retirement_native_release_test.exe failed ($LASTEXITCODE)" }

$S1Log = Join-Path $Out "retirement_shell.log"
$S1Done = Join-Path $Out "retirement_shell.done"
$S1Cmd = Join-Path $Out "retirement_shell.cmd"
$S1Body = @"
@echo off
setlocal
set "BLOOD_UI_FORCE_WARP=1"
echo === FRAME_TEST === > "$S1Log"
"$FrameExe" >> "$S1Log" 2>&1
echo FRAME_EXIT=%errorlevel% >> "$S1Log"
echo === SHELL_TEST === >> "$S1Log"
"$ShellExe" >> "$S1Log" 2>&1
echo SHELL_EXIT=%errorlevel% >> "$S1Log"
echo === STRICT_BLOOD === >> "$S1Log"
"$StrictBloodExe" >> "$S1Log" 2>&1
echo STRICT_BLOOD_EXIT=%errorlevel% >> "$S1Log"
echo DONE > "$S1Done"
"@
[System.IO.File]::WriteAllText($S1Cmd, $S1Body, $Utf8NoBom)

if ((Get-Process -Id $PID).SessionId -eq 0) {
    Write-Host "Session 0 detected; dispatching hidden WARP shell retirement checks via temporary schtasks /IT..."
    $TaskName = "VeinWinRetire_$PID`_$([int][double]::Parse((Get-Date -UFormat '%s')))"
    $Created = $false
    try {
        schtasks /Create /TN $TaskName /TR "`"$S1Cmd`"" /SC ONCE /ST 00:00 /IT /F | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "schtasks /Create failed" }
        $Created = $true
        schtasks /Run /TN $TaskName | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "schtasks /Run failed" }
        $Deadline = (Get-Date).AddSeconds(60)
        while (-not (Test-Path $S1Done) -and (Get-Date) -lt $Deadline) {
            Start-Sleep -Milliseconds 250
        }
        if (-not (Test-Path $S1Done)) {
            throw "Timed out waiting for hidden WARP shell retirement checks"
        }
    } finally {
        if ($Created) {
            schtasks /Delete /TN $TaskName /F | Out-Null
        }
    }
} else {
    cmd.exe /c $S1Cmd
}

$LogText = Get-Content -LiteralPath $S1Log -Raw -Encoding UTF8
Write-Host $LogText
foreach ($req in @(
    "FRAME_EXIT=0",
    "SHELL_EXIT=0",
    "STRICT_BLOOD_EXIT=0",
    "NATIVE_FRAME_PRE_EXECUTE_ADMISSION_EXACT_ACK_OK",
    "HWND_PARTIAL_CUSTODY_OK",
    "DCOMP_PARTIAL_CUSTODY_OK",
    "EXACT_READY_SHELL_CLOSE_ACK_OK",
    "BLOOD_STRICT_TREE_NATIVE_RETIREMENT_ACK_OK"
)) {
    if (-not $LogText.Contains($req)) {
        throw "Missing required marker: $req"
    }
}
Write-Host "WIN_RETIREMENT_NATIVE_GATE_OK"
