param(
    [Parameter(Mandatory=$true)][string]$BloodSource,
    [string]$ClangExe = "clang.exe",
    [ValidateSet("0.0.26", "0.0.27")][string]$BloodVersion = "0.0.26"
)
$ErrorActionPreference = "Stop"
$Repo = Split-Path -Parent $PSScriptRoot
$Source = (Resolve-Path -LiteralPath $BloodSource).Path
$Pin = "5e39bf1df33b6f948a10ad29dc8060682bf0233d"
$UiTree = "b3426c1b1eb57aec47bd85e4e2729298e14d70dd"
if ($BloodVersion -eq "0.0.27") {
    $Pin = "635fdfc3b31d20361847ba01d5da6d3fd8193937"
    $UiTree = "e899f50c8da8e98976f5ef6e2c5a22707985cb95"
}
if ((git -C $Source rev-parse HEAD) -ne $Pin -or
    (git -C $Source rev-parse "${Pin}:pkg/ui") -ne $UiTree) {
    throw "Expected official Blood $BloodVersion source checkout"
}
# Run in an x64 Visual Studio developer shell with Clang on PATH.
$Out = Join-Path ([System.IO.Path]::GetTempPath()) ("vein-uia-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $Out | Out-Null
Write-Host "Evidence directory: $Out"
$Archive = Join-Path $Out "source.tar"
git -C $Source archive --format=tar -o $Archive $Pin pkg/ui
if ($LASTEXITCODE -ne 0) { throw "Archive failed" }
tar -xf $Archive -C $Out
if ($LASTEXITCODE -ne 0) { throw "Extraction failed" }

$Ui = Join-Path $Out "pkg/ui"
$Fixture = Join-Path $Repo "fixtures/blood26-win-uia-incarnation/probe.c"
$Patch = Join-Path $Repo "patches/blood-v0.0.26-win-uia-incarnation.patch"
$Native = Join-Path $Ui "win/uia_win.c"
$Probe = Join-Path $Out "probe.exe"
$Smoke = Join-Path $Out "smoke.exe"

function Assert-Hash([string]$File,[string]$Expected) {
    if ((Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash.ToLowerInvariant() -ne $Expected) {
        throw "Unexpected source hash: $File"
    }
}
Assert-Hash $Native "91a39fbbf71803b5e3e674171ef43463962de3351d77743412269c0357d9b385"
Assert-Hash (Join-Path $Ui "win/smoke_uia_win.c") "5b5ff0cec96c5d11429c05d79c0645a540439e3c0d3f8c379ba792d551e91895"
function Compile-Local([string]$InputFile,[string]$OutputFile,[string[]]$ExtraFlags = @()) {
    & $ClangExe -std=c23 -O1 -Wall -Wextra -Wshadow -Werror --target=x86_64-pc-windows-msvc -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE -DCOBJMACROS @ExtraFlags "-I$Ui" "-I$Ui/win" "-I$Ui/mac" $InputFile -lole32 -loleaut32 -ldwmapi -luser32 -o $OutputFile
    if ($LASTEXITCODE -ne 0) { throw "Native compile failed" }
}
Compile-Local $Fixture $Probe
$Red = & $Probe
$RedExit = $LASTEXITCODE
$Red | Tee-Object -FilePath (Join-Path $Out "red.txt")
if ($RedExit -ne 12 -or ($Red -join " ") -notmatch "old_after_recreate=0x00000000 stale_action_calls=1") {
    throw "Stock source did not reproduce the exact stale provider action"
}
git -C $Out apply --check $Patch
if ($LASTEXITCODE -ne 0) { throw "Patch preimage failed" }
git -C $Out apply $Patch
if ($LASTEXITCODE -ne 0) { throw "Patch apply failed" }
Assert-Hash $Native "fe84df1f67b7eb7ca8fc1d8c345f27c26010c41be652e4b6664e8dedb4d72256"
Compile-Local $Fixture $Probe @("-DVEIN_TEST_UIA_INCARNATION=1")
$Green = & $Probe
$GreenExit = $LASTEXITCODE
$Green | Tee-Object -FilePath (Join-Path $Out "green.txt")
if ($GreenExit -ne 0 -or ($Green -join " ") -notmatch "old_after_recreate=0x80040201 stale_action_calls=0" -or
    ($Green -join " ") -notmatch "counter_exhaustion_refused=1 existing_entry_stable=1" -or
    ($Green -join " ") -notmatch "stale_target_refused=1 root_navigation=1 child_navigation=1 hit=1 focus=1") {
    throw "Patched regression failed"
}
Compile-Local (Join-Path $Ui "win/smoke_uia_win.c") $Smoke
$SmokeResult = & $Smoke
$SmokeExit = $LASTEXITCODE
$SmokeResult | Tee-Object -FilePath (Join-Path $Out "smoke.txt")
if ($SmokeExit -ne 0) { throw "Official UIA smoke failed" }
Write-Host "WIN_UIA_INCARNATION_OK"
