# Windows list replay

[Results and bounds](../../evidence/win324/README.md). Use Python 3.12+,
Git, the [#320 revisions](../list320/build.py) and fresh scratch directories
outside Git. The opt-in renderer is [vertopolkaLF/blood-ui-d3d11](https://github.com/vertopolkaLF/blood-ui-d3d11/tree/415fa115a1b23ec2ff1b4430134447b8d0c219b1)
(MIT, including Anomaly notices). The stager verifies the native tree and
file hashes, reuses the historical .27 compatibility diff on the pinned HEAD
archive, and retains notices. No historical Blood runtime is staged. The
candidate uses grayscale DirectWrite without shader reload.

From the repository root on the cross-build machine, point B at Blood,
D at the renderer checkout, C at the HEAD compiler and T at scratch.

```sh
F=fixtures/win324
python3 -m unittest discover "$F"
python3 "$F/test_stage.py" "$B" "$D" # append GPUI and Rune checkout paths for offline Cargo metadata
python3 "$F/stage.py" "$B" "$T/stock324"
python3 "$F/stage.py" "$B" "$T/exp324" --d3d11 "$D"
python3 "$F/stage.py" "$B" "$T/hs324" --headless
python3 "$F/stage.py" "$B" "$T/diag324" --headless --log-d3d12
python3 "$F/stage.py" "$B" "$T/he324" --headless --d3d11 "$D"
for name in stock324 exp324 hs324 diag324 he324; do
  python3 "$F/emit.py" "$C" "$T/$name"
done
```

Copy the five ir subdirectories under their respective names and repeat.ps1
into a new scratch directory on Windows. Run there from an x64 VS developer
PowerShell with LLVM available. The bootstrap script links the sample under
the compiler's default filename. Only the two headless programs run here.

```powershell
foreach ($n in 'stock324','exp324','hs324','diag324','he324') {
    powershell -NoProfile -File "$n\ir\bootstrap.ps1"
    if ($LASTEXITCODE) { throw $n }
}
powershell -NoProfile -File repeat.ps1
```

For uninstrumented rollback use hs324 in place of diag324. Never reuse
a candidate staging directory. Omit both renderer options for pristine
D3D12. For visible adapter logging add --log-d3d12 to a fresh stock build.

## Dedicated foreground desktop

On Windows, from the repository root, use clean upstream GPUI and Rune
checkouts at the #320 pins. Build with Cargo release, preserving final
Cargo.lock files. Rune uses flat-core, text-system-core and direct-dx12.
GPUI uses runtime_shaders and font-kit. No Mac driver is linked.

```powershell
python fixtures/win324/stage.py $GPUI "$T/gpui" --reference gpui
python fixtures/win324/stage.py $Rune "$T/rune" --reference rune
foreach ($n in 'gpui','rune') {
    cargo build --release --manifest-path "$T/$n/Cargo.toml"
    Copy-Item "$T/$n/target/release/list324-$n.exe" "$T/$n.exe"
}
Copy-Item "$T/stock324/ir/blood0.exe" "$T/d3d12.exe"
Copy-Item "$T/exp324/ir/blood0.exe" "$T/d3d11.exe"
powershell -NoProfile -File fixtures/win324/observe.ps1 -Build $T -Out "$T/trials"
python fixtures/win324/match.py "$T/trials"
```

Use an unobstructed, unlocked test desktop. The controller captures screen
pixels within the client's bounds. Keep captures private. It fits the client,
posts button messages to its own window to advance #320 steps, hides and
restores it, and keeps failed trials. This is scripted scroll state, not
wheel handling. Preserve raw samples (index, action, elapsed ms, process CPU
100 ns ticks, private bytes, working set bytes). CPU is a percentage of one
core over 2–7 s idle and 8–13 s live (checkpoints 3–8), with memory at the end of each interval.
Instrumentation includes capture overhead. No frame timing is inferred.

**The checker refuses unreviewed trials.** Independently review each capture
and native event/receipt log. Save per-trial native evidence in native.txt,
including actual device, backend, monitor cadence, toolchain and exact display
identities. In review.json use the [trace schema](../list320/trace.py)
(digest and checkpoints), transcribing actual labels, selection and observed
updates. Never substitute expected output. Add machine, adapter, driver,
hz, mode (release), surface (hardware), font (Arial), revision, backend
(d3d12/d3d11 for Blood), display (confirmed only with exact evidence) and
receipts (one identity string per checkpoint, null for hide). Record unknown
when evidence is missing. The checker tests consistency and cannot authenticate
the observer. The stock programs supply no native display receipt feed.

Run target recreation separately. Record a press on the old owner, destroy
and recreate the target with the same key, release, then perform a fresh
click. Require no old action and exactly one fresh action, linked to the new
generation's confirmed display. Hide/restore alone cannot establish this.
