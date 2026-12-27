# Network-free Windows #140 Native Gauge Parity & #142 D3D12 Rest/Residency Gate
param(
    [string]$Pin = (Join-Path $env:USERPROFILE "vein-pin"),
    [string]$Work = "",
    [int]$DwellMs = 10500,
    [int]$HiddenMs = 1000,
    [int]$Reps = 3
)

$ErrorActionPreference = "Stop"
if ($DwellMs -lt 500 -or $HiddenMs -lt 100 -or $Reps -lt 3) {
    throw "Invalid parameters: require DwellMs>=500, HiddenMs>=100, Reps>=3"
}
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

$WorkRoot = if (-not [string]::IsNullOrWhiteSpace($Work)) { Join-Path $Work "build" } else { Join-Path ([IO.Path]::GetTempPath()) "vein-win-residency" }
New-Item -ItemType Directory -Force -Path $WorkRoot | Out-Null
$Stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$Out = Join-Path $WorkRoot ("win-residency-$Stamp-" + [guid]::NewGuid().ToString("N"))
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

foreach ($p in @("flow", "anchors", "planned-grid", "composite", "environment", "wheel-residual", "live-resize", "win-host", "win-present-witness", "win-uia-ime", "win-input-authority", "win-residency")) {
    Apply-VerifiedPatch -PatchName $p
}

Copy-Item -Recurse -Force (Join-Path $Repo "engine") (Join-Path $Ws "engine")
Copy-Item -Recurse -Force (Join-Path $Repo "host_win") (Join-Path $Ws "host_win")
New-Item -ItemType Directory -Force -Path (Join-Path $Ws "fixtures") | Out-Null
Copy-Item -Recurse -Force (Join-Path $Repo "fixtures\win-host") (Join-Path $Ws "fixtures\win-host")

$Utf8NoBom = New-Object System.Text.UTF8Encoding $false
$WorkspaceBlood = @'
Workspace { members: ["pkg/ui", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/abi", "pkg/verify", "engine", "host_win", "fixtures/win-host"] }
'@
[System.IO.File]::WriteAllText((Join-Path $Ws "workspace.blood"), $WorkspaceBlood, $Utf8NoBom)

$GaugeExe = Join-Path $Out "win_native_gauge.exe"
$ObjCache = Join-Path $Out "obj-cache"
$PkgCache = Join-Path $Out "pkg-cache"
$BuildCmd = Join-Path $Out "build_residency.cmd"
$BuildCmdBody = @"
@echo off
call "$VcVars" >nul 2>&1
set "PATH=C:\Program Files\LLVM\bin;$PinDir\tc\bin;%PATH%"
set "BLOOD_STD_STORE=$StdStore"
set "BLOOD_OBJ_CACHE=$ObjCache"
set "BLOOD_PKG_CACHE=$PkgCache"
set "BLOOD_NO_VERDICT_CACHE=1"
cd /d "$Ws"

echo === Compile win_native_gauge.exe ===
clang.exe -std=c23 -O2 -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE -DCOBJMACROS --target=x86_64-pc-windows-msvc -Ipkg/ui -Ipkg/ui/win -Ipkg/ui/mac fixtures/win-host/win_native_gauge.c pkg/ui/win/d3d12_win.c pkg/ui/win/shell_win.c pkg/ui/win/text_win.c pkg/ui/win/uia_win.c -ld3d12 -ldxgi -ldcomp -ldwrite -limm32 -lole32 -loleaut32 -ldwmapi -ldxguid -luuid -luser32 -lgdi32 -lpsapi -o "$GaugeExe" || exit /b 1

echo === Blood test fixtures/win-host/residency_tests.blood (portable) ===
blood.exe test fixtures/win-host/residency_tests.blood -k portable || exit /b 1
"@
[System.IO.File]::WriteAllText($BuildCmd, $BuildCmdBody, $Utf8NoBom)

cmd.exe /c $BuildCmd
if ($LASTEXITCODE -ne 0) { throw "Build or portable residency_tests failed (exit=$LASTEXITCODE)" }

$S1Log = Join-Path $Out "residency_session1.log"
$S1Done = Join-Path $Out "residency_session1.done"
$S1Cmd = Join-Path $Out "residency_session1.cmd"
$S1Body = @"
@echo off
setlocal
call "$VcVars" >nul 2>&1
set "PATH=C:\Program Files\LLVM\bin;$PinDir\tc\bin;%PATH%"
set "BLOOD_STD_STORE=$StdStore"
set "BLOOD_OBJ_CACHE=$ObjCache"
set "BLOOD_PKG_CACHE=$PkgCache"
set "BLOOD_NO_VERDICT_CACHE=1"
cd /d "$Ws"
echo === Blood test fixtures/win-host/residency_tests.blood (HW) === > "$S1Log"
set "BLOOD_UI_FORCE_WARP="
blood.exe test fixtures/win-host/residency_tests.blood >> "$S1Log" 2>&1
echo RESIDENCY_HW_EXIT=%errorlevel% >> "$S1Log"
echo === Blood test fixtures/win-host/residency_tests.blood (WARP) === >> "$S1Log"
set "BLOOD_UI_FORCE_WARP=1"
blood.exe test fixtures/win-host/residency_tests.blood >> "$S1Log" 2>&1
echo RESIDENCY_WARP_EXIT=%errorlevel% >> "$S1Log"
echo DONE > "$S1Done"
"@
[System.IO.File]::WriteAllText($S1Cmd, $S1Body, $Utf8NoBom)

if ((Get-Process -Id $PID).SessionId -eq 0) {
    Write-Host "Session 0 detected; dispatching live Standard swapchain residency_tests.blood via temporary schtasks /IT..."
    $TaskName = "VeinWinResidency_$PID`_$([int][double]::Parse((Get-Date -UFormat '%s')))"
    $Created = $false
    try {
        schtasks /Create /TN $TaskName /TR "`"$S1Cmd`"" /SC ONCE /ST 00:00 /IT /F | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "schtasks /Create failed" }
        $Created = $true
        schtasks /Run /TN $TaskName | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "schtasks /Run failed" }
        $Deadline = (Get-Date).AddSeconds(180)
        while (-not (Test-Path $S1Done) -and (Get-Date) -lt $Deadline) {
            Start-Sleep -Milliseconds 250
        }
        if (-not (Test-Path $S1Done)) {
            throw "Timed out waiting for Session 1 residency_tests.blood"
        }
    } finally {
        if ($Created) {
            schtasks /Delete /TN $TaskName /F | Out-Null
        }
    }
} else {
    cmd.exe /c $S1Cmd
}

$S1LogText = Get-Content -LiteralPath $S1Log -Raw -Encoding UTF8
Write-Host $S1LogText
if (-not $S1LogText.Contains("RESIDENCY_HW_EXIT=0") -or -not $S1LogText.Contains("RESIDENCY_WARP_EXIT=0")) {
    throw "Live residency_tests.blood failed in Session 1"
}

$SummaryPy = Join-Path $Out "summarize_residency.py"
$SummaryPyBody = @'
import json, pathlib, statistics, subprocess, sys

gauge_exe, out_dir, dwell_ms, hidden_ms, reps = sys.argv[1], pathlib.Path(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])

gauge_results = {}
for mode, warp_env in [("hw", "0"), ("warp", "1")]:
    env = {"PATH": __import__("os").environ.get("PATH", ""), "SystemRoot": __import__("os").environ.get("SystemRoot", r"C:\Windows")}
    if warp_env == "1":
        env["BLOOD_UI_FORCE_WARP"] = "1"
    p = subprocess.run([gauge_exe], env=env, capture_output=True, text=True, check=True, timeout=60)
    (out_dir / f"gauge_{mode}.txt").write_text(p.stdout, encoding="utf-8")
    assert "WIN_RESIDENCY_FAULT_AND_ISOLATION_OK" in p.stdout
    assert "WIN_SHELL_ABI_RESIDENCY_OK" in p.stdout
    assert "WIN_NATIVE_GAUGE_OK" in p.stdout
    rows = []
    for ln in p.stdout.splitlines():
        if ln.startswith("NATIVE_GAUGE_WIN "):
            kv = {k: int(v) for k, v in (tok.split("=", 1) for tok in ln.split()[1:])}
            rows.append(kv)
    off = [r for r in rows if r["enabled"] == 0]
    on = [r for r in rows if r["enabled"] == 1]
    assert len(off) == 3 and len(on) == 3 and all(r["balanced"] == 1 for r in rows)
    med_off = statistics.median([r["elapsed_ns"] for r in off])
    med_on = statistics.median([r["elapsed_ns"] for r in on])
    gauge_results[mode] = {
        "elapsed_median_ns_disabled": med_off,
        "elapsed_median_ns_enabled": med_on,
        "overhead_ratio": round(med_on / med_off, 4) if med_off > 0 else 1.0,
        "samples": rows,
    }

arms = [("baseline", 0), ("idle_2s", 2000), ("idle_10s", 10000)]
rest_results = {}
for mode in ["hw", "warp"]:
    mode_arms = {}
    for arm_name, idle_ms in arms:
        trials = []
        for rep in range(1, reps + 1):
            env = {
                "PATH": __import__("os").environ.get("PATH", ""),
                "SystemRoot": __import__("os").environ.get("SystemRoot", r"C:\Windows"),
                "VEIN_REST_MODE": mode,
                "VEIN_REST_IDLE_MS": str(idle_ms),
                "VEIN_REST_DWELL_MS": str(dwell_ms),
                "VEIN_REST_HIDDEN_MS": str(hidden_ms),
            }
            if mode == "warp":
                env["BLOOD_UI_FORCE_WARP"] = "1"
            p = subprocess.run([gauge_exe, "--rest-trial"], env=env, capture_output=True, text=True, check=True, timeout=60)
            phases = {}
            summary = {}
            for ln in p.stdout.splitlines():
                if ln.startswith("REST_PHASE "):
                    kv = {k: v for k, v in (tok.split("=", 1) for tok in ln.split()[1:])}
                    phases[kv["phase"]] = kv
                elif ln.startswith("REST_TRIAL_OK "):
                    summary = {k: v for k, v in (tok.split("=", 1) for tok in ln.split()[1:])}
            assert "restore_ns" in summary and int(summary.get("leaked", -1)) == 0
            assert all(k in phases for k in ("active", "visible_idle", "hidden", "restored"))
            trials.append({"rep": rep, "phases": phases, "summary": summary})
        restore_vals = [int(t["summary"]["restore_ns"]) for t in trials]
        priv_vals = [int(t["phases"]["visible_idle"]["priv_bytes"]) for t in trials]
        ws_vals = [int(t["phases"]["visible_idle"]["ws_bytes"]) for t in trials]
        mode_arms[arm_name] = {
            "idle_ms": idle_ms,
            "reps": len(trials),
            "restore_median_ns": int(statistics.median(restore_vals)),
            "restore_max_ns": max(restore_vals),
            "idle_stage_bytes_median": int(statistics.median([int(t["phases"]["visible_idle"]["stage_bytes"]) for t in trials])),
            "idle_priv_bytes_median": int(statistics.median(priv_vals)),
            "idle_ws_bytes_median": int(statistics.median(ws_vals)),
            "idle_priv_samples": priv_vals,
            "idle_ws_samples": ws_vals,
            "hidden_target_bytes_median": int(statistics.median([int(t["phases"]["hidden"]["target_bytes"]) for t in trials])),
            "leaked_total": sum(int(t["summary"]["leaked"]) for t in trials),
            "trials": trials,
        }
    base = mode_arms["baseline"]
    lane_decision = "NO_GO_RETAIN_DEFAULT"
    lane_reason = "Visible-idle staging trim did not produce >=5% and >=1 MiB PrivateBytes + WorkingSet reduction across all reps; hidden target reclamation already active."
    for cand_name in ("idle_2s", "idle_10s"):
        cand = mode_arms[cand_name]
        base_priv_med = base["idle_priv_bytes_median"]
        cand_priv_med = cand["idle_priv_bytes_median"]
        base_ws_med = base["idle_ws_bytes_median"]
        cand_ws_med = cand["idle_ws_bytes_median"]
        consistent_priv = all(c < b for c, b in zip(cand["idle_priv_samples"], base["idle_priv_samples"]))
        consistent_ws = all(c < b for c, b in zip(cand["idle_ws_samples"], base["idle_ws_samples"]))
        restore_ok = cand["restore_max_ns"] <= 100_000_000
        leaks_ok = cand["leaked_total"] == 0
        if base_priv_med > 0 and base_ws_med > 0 and consistent_priv and consistent_ws and restore_ok and leaks_ok:
            saved_priv = base_priv_med - cand_priv_med
            saved_ws = base_ws_med - cand_ws_med
            if saved_priv >= 1_048_576 and (saved_priv / base_priv_med) >= 0.05 and saved_ws >= 1_048_576 and (saved_ws / base_ws_med) >= 0.05:
                lane_decision = f"ADOPT_{cand_name.upper()}"
                lane_reason = (
                    f"{cand_name} saved {saved_priv} B PrivateBytes ({saved_priv / base_priv_med * 100:.2f}%) "
                    f"and {saved_ws} B WorkingSet ({saved_ws / base_ws_med * 100:.2f}%) across all reps "
                    f"with restore_max={cand['restore_max_ns']} ns <= 100 ms and leaked=0."
                )
                break
    rest_results[mode] = {
        "policy_decision": lane_decision,
        "reason": lane_reason,
        "arms": mode_arms,
    }

decisions = {m: rest_results[m]["policy_decision"] for m in ("hw", "warp")}
overall_decision = decisions["hw"] if decisions["hw"] == decisions["warp"] else "NO_GO_RETAIN_DEFAULT"

report = {
    "status": "PASS",
    "policy_decision": overall_decision,
    "gauges_140": gauge_results,
    "residency_142": rest_results,
}
(out_dir / "win_residency_summary.json").write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
print(f"WIN_RESIDENCY_GATE_OK policy_decision={overall_decision} hw={decisions['hw']} warp={decisions['warp']}")
'@
[System.IO.File]::WriteAllText($SummaryPy, $SummaryPyBody, $Utf8NoBom)

python $SummaryPy $GaugeExe $Out $DwellMs $HiddenMs $Reps
if ($LASTEXITCODE -ne 0) { throw "summarize_residency.py failed (exit=$LASTEXITCODE)" }
