# Reproduce the Blood .25 renderer diagnostic

Use Windows x64, an installed official Blood 0.0.25 release (Windows archive SHA256 `5a1b0c39c73243f5371d05e60f9f9880255f1d8e3b5069a86c4c77f4bf81b914`), Clang and Visual Studio Build Tools. Run in an x64 Native Tools PowerShell prompt. From the root of this Vein checkout, point `$release` at the extracted official release; do not change global PATH or installed Blood.

```powershell
$vein = (Resolve-Path .).Path
$draft = Join-Path $vein "evidence/win-d3d11-blood25"
$root = Join-Path $env:TEMP ("blood-d3d11-025-" + [guid]::NewGuid().ToString("N"))
$ws = Join-Path $root "source"
New-Item -ItemType Directory $root,$ws | Out-Null
git clone --depth=1 --branch v0.0.25 https://github.com/anomalyco/blood.git (Join-Path $root "blood")
git clone --depth=1 --branch v0.1.0 https://github.com/vertopolkaLF/blood-ui-d3d11.git (Join-Path $root "renderer")
git -C (Join-Path $root "blood") rev-parse HEAD
git -C (Join-Path $root "renderer") rev-parse HEAD
# Confirm 427981f4d5a53da52eaa1f70b75170bd23c2de46 and 415fa115a1b23ec2ff1b4430134447b8d0c219b1.
git -C (Join-Path $root "blood") archive -o (Join-Path $root "blood.tar") 427981f4d5a53da52eaa1f70b75170bd23c2de46 pkg/ui pkg/abi pkg/gpu pkg/color pkg/motion pkg/verify
tar.exe -xf (Join-Path $root "blood.tar") -C $ws
# On the D3D11 leg only, stage the exact overlay and verify all digests.
python (Join-Path $vein "scripts/stage-win-d3d11.py") $ws (Join-Path $root "renderer") --blood-version 0.0.25
Copy-Item (Join-Path $draft "upstream_probe.blood") (Join-Path $ws "pkg/ui/examples/upstream_probe.blood")
Copy-Item (Join-Path $draft "workspace.blood") (Join-Path $ws "workspace.blood")
$env:BLOOD_STD_STORE = Join-Path $release "share/blood/std-store"
$env:BLOOD_PKG_CACHE = Join-Path $root "pkg-cache"
$env:BLOOD_OBJ_CACHE = Join-Path $root "obj-cache"
$env:BLOOD_NO_VERDICT_CACHE = "1"
Set-Location $ws
& (Join-Path $release "bin/blood.exe") --db (Join-Path $root "db") build ui.upstream_probe.main -o (Join-Path $root "tick.exe")
Get-FileHash (Join-Path $root "tick.exe")
```

Run the probe **in a logged-in interactive desktop as the ordinary user**. Do not run concurrently with builds or another benchmark. It launches and closes only its own specimen, resizes to the exact client area, toggles the app's own UIA control, and verifies the AMD hardware trace after close. Its original “Accepted ticks” label is only the application counter observed through UIA, not a display receipt.

```powershell
powershell.exe -NoProfile -File (Join-Path $draft "probe.ps1") -Stage $root -Lane d3d11
Get-Content (Join-Path $root "proof.json")
# COMPLETE_DIAGNOSTIC exits 0; BLOCKED exits 2.
```

For the stock reference, create a separate fresh workspace with the same commands but omit only the stage overlay call above; run the same probe with `-Lane base`. After it exits, use that same stock executable with `-Lane warp` for the explicit process-local WARP opt-in. Save each proof before repeating a run. No system configuration is altered. Public aggregate results omit device IDs and timestamps; local diagnostic stdout/stderr remain available to the operator.

Portable verification (requires the two exact local Git checkouts, no compiler or native window):

```text
python scripts/test-stage-win-d3d11.py <pristine-blood-0.0.25-source> <renderer-source> --blood-version 0.0.25
```

This verifies canonical and renderer preimages, tested postimages, duplicate/stale/wrong-source refusal, Git-worktree refusal and rollback after an intentional postimage mismatch.

This is a compatibility/measurement reproduction, not a finished general renderer selection API. Not-run gates are enumerated in README.md.
