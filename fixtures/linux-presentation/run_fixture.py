#!/usr/bin/env python3
"""Fixture-only Wayland presentation feedback. No real user display or GPU use."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import signal
import resource
import subprocess as sp
import tempfile
import time

SOURCE = Path(__file__).resolve().parent

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def check_scratch_gauge(rows, gauge, mapping):
    # Requested CPU scratch bytes are a disjoint category, not a mapping
    # total or proof that the allocator/OS returned resident pages.
    expected = max(row["width"] * row["height"] * 4 for row in rows)
    fields = {"owner", "before_disconnect_bytes", "bytes", "peak_bytes", "acquired", "released", "valid", "balanced"}
    assert isinstance(gauge, dict) and set(gauge) == fields
    assert gauge["valid"] is True and gauge["balanced"] is True
    assert all(type(gauge[key]) is int for key in fields - {"valid", "balanced"})
    assert all(row["surface"] == gauge["owner"] for row in rows)
    assert gauge["owner"] == mapping["owner"]
    assert gauge["before_disconnect_bytes"] == gauge["bytes"] == 0
    assert gauge["peak_bytes"] == expected
    assert gauge["acquired"] == gauge["released"] == len(rows)


IDLE_COMPARE=("cpu-packet-idle-control-long","cpu-packet-idle-reclaim-2s-long","cpu-packet-idle-reclaim-10s-long")

def check_owned_compositor(receipt):
    assert receipt["weston_exit"] == 0
    assert receipt["socket_removed"] is True and receipt["owned_process_group_gone"] is True


def check_process_memory(samples, phases=("active","threshold","idle","wake","close")):
    assert isinstance(samples,list) and len(samples)==len(phases)
    for phase, sample in zip(phases,samples):
        assert isinstance(sample,dict) and set(sample)=={"phase","rss_kib","private_kib"}
        assert sample["phase"]==phase
        rss, private = sample["rss_kib"], sample["private_kib"]
        if rss is None and private is None:
            continue
        assert type(rss) is int and type(private) is int and rss>0 and 0<=private<=rss


HIDDEN = "cpu-packet-hidden"


def check_hidden(mode):
    rows, gauge, cycles = mode["rows"], mode["mapping_gauge"], mode["hidden"]
    check_process_memory(mode["process_memory"], ["hidden", "restore"] * 3 + ["close"])
    rows=sorted(rows,key=lambda f:f["serial"])
    assert len(cycles)==3 and len(rows)==5
    assert [f["serial"] for f in rows]==[1,2,3,4,5]
    # Linux clock IDs are part of the saved report, even on a macOS replay.
    assert rows[0]["clock_id"] in (1, 4)
    for f in rows:
        assert all(type(f[k]) is int and f[k] > 0 for k in (
            "serial", "surface", "geometry_gen", "feedback_id", "clock_id",
            "commit_ns", "presented_ns", "width", "height", "raw_presented"))
        assert f["mode"] == HIDDEN and f["surface"] == gauge["owner"]
        assert f["clock_id"] == rows[0]["clock_id"] and f["invalidated"] is False
        assert f["raw_discarded"] == 0
        assert all(f[k] is True for k in ("submitted", "frame_called", "cpu_packet_checked", "buffer_released"))
    assert all(a["presented_ns"] <= b["commit_ns"] for a,b in zip(rows, rows[1:]))
    assert all(f["status"]=="DISPLAYED" and f["raw_presented"]==1
               and f["presented_ns"]>=f["commit_ns"]>0 for f in rows)
    assert gauge["balanced"] and gauge["valid"] and gauge["closed"] and gauge["mapped_bytes"]==0
    assert gauge["acquired"]==gauge["released"]==5
    check_scratch_gauge(rows,mode["scratch_gauge"],gauge)
    size = rows[0]["width"]*rows[0]["height"]*4
    assert gauge["before_disconnect_bytes"]==cycles[-1]["restored"]
    assert gauge["peak_mapped_bytes"]==max([2*size]+[c["restored"] for c in cycles])
    for i,cycle in enumerate(cycles):
        frame=rows[i+2]
        scale=(1,2,1)[i]
        assert all(type(v) is int and v >= 0 for v in cycle.values())
        assert int(cycle["retained"] > 0) <= cycle["held"] <= 2
        assert cycle["scale"]==scale and cycle["latency_ns"]>0 and cycle["pump_calls"]>0
        assert cycle["before"]==(cycles[i-1]["restored"] if i else 2*size)
        assert cycle["retained"] in (0,(1,1,4)[i]*size)
        assert cycle["restored"]==cycle["retained"]+size*scale*scale
        assert frame["geometry_gen"]>rows[i+1]["geometry_gen"]
        assert frame["width"]==rows[0]["width"]*scale and frame["height"]==rows[0]["height"]*scale


def check_report(result, cpu_packet=False, mapping_gauge=False, idle_reclaim=False, idle_compare=False, hidden=False):
    modes = {m["mode"]: m for m in result["modes"] if m["mode"] not in IDLE_COMPARE and m["mode"] != HIDDEN}
    hidden_runs=[m for m in result["modes"] if m["mode"] == HIDDEN]
    assert [m["trial"] for m in hidden_runs]==([1,2,3] if hidden else [])
    for mode in hidden_runs:
        check_hidden(mode)
    trials=[m for m in result["modes"] if m["mode"] in IDLE_COMPARE]
    assert {(m["mode"],m["trial"]) for m in trials}==({(name,trial) for name in IDLE_COMPARE for trial in (1,2,3)} if idle_compare else set())
    assert len(trials)==(9 if idle_compare else 0)
    expected = {"presented", "no-feedback", "destroy"}
    if cpu_packet:
        expected.add("cpu-packet")
    if idle_reclaim:
        expected.update(("cpu-packet-idle-control","cpu-packet-idle-reclaim"))
    assert set(modes) == expected
    assert all(m["exit"] == 0 for m in result["modes"])
    if idle_compare or hidden:
        assert result["compositor_scope"]=="one owned compositor per mode"
        assert result["compositor_receipts"]==[mode["compositor"] for mode in result["modes"]]
        for mode in result["modes"]:
            check_owned_compositor(mode["compositor"])
    for name in ("presented", "cpu-packet") if cpu_packet else ("presented",):
        positive = modes[name]["rows"]
        assert len(positive) == 2
        assert positive[0]["feedback_id"] != positive[1]["feedback_id"]
        assert [r["serial"] for r in positive] == [1, 2]
        assert all(r["status"] == "DISPLAYED" and r["raw_presented"] == 1
                   and r["submitted"] and r["presented_ns"] >= r["commit_ns"] > 0
                   and r["clock_id"] in (time.CLOCK_MONOTONIC, time.CLOCK_MONOTONIC_RAW)
                   and r["buffer_released"] for r in positive)
        if name == "cpu-packet":
            assert all(r["cpu_packet_checked"] for r in positive)
    unknown, = modes["no-feedback"]["rows"]
    assert unknown["submitted"] and unknown["status"] == "UNKNOWN"
    assert unknown["presented_ns"] == unknown["raw_presented"] == unknown["raw_discarded"] == 0
    assert unknown["frame_called"] and unknown["buffer_released"]
    destroyed, = modes["destroy"]["rows"]
    assert destroyed["submitted"] and destroyed["status"] == "DROPPED"
    assert destroyed["raw_discarded"] == 1 and destroyed["raw_presented"] == destroyed["presented_ns"] == 0
    assert destroyed["invalidated"] and destroyed["buffer_released"]
    if mapping_gauge:
        for mode in result["modes"]:
            if mode["mode"]==HIDDEN: continue
            if mode["mode"].startswith("cpu-packet-idle-"):
                check_process_memory(mode.get("process_memory"))
                rows,gauge,rest=mode["rows"],mode["mapping_gauge"],mode["idle_reclaim"]
                assert len(rows)==2+rest["restored"] and [r["serial"] for r in rows]==list(range(1,len(rows)+1))
                assert all(r["submitted"] and r["status"]=="DISPLAYED" and r["cpu_packet_checked"] for r in rows)
                assert all(r["surface"]==rows[0]["surface"] for r in rows)
                assert gauge["balanced"] and gauge["valid"] and gauge["closed"] and gauge["mapped_bytes"]==0
                assert gauge["acquired"]==gauge["released"]==len(rows)
                assert rest["trim"]==("reclaim" in mode["mode"] and "control" not in mode["mode"])
                expected_threshold=10 if mode["mode"] in (IDLE_COMPARE[0],IDLE_COMPARE[2]) else 2
                expected_horizon=11 if mode["mode"] in IDLE_COMPARE else 2
                assert rest["threshold_s"]==expected_threshold and rest["horizon_s"]==expected_horizon
                assert rest["threshold_elapsed_ns"]>=expected_threshold*10**9 and rest["idle_elapsed_ns"]>=expected_horizon*10**9
                assert rest["idle_cpu_ns"]>=0 and rest["idle_pump_calls"]>0
                assert (rest["wake_to_receipt_ns"]>0)==bool(rest["restored"])
                assert rest["end_idle_bytes"]==rest["after_bytes"]
                assert rest["before_bytes"]==sum(r["width"]*r["height"]*4 for r in rows[:2])
                assert rest["after_bytes"]+rest["reclaimed_bytes"]==rest["before_bytes"]
                assert 0<=rest["eligible_at_threshold_bytes"]<=sum(r["width"]*r["height"]*4 for r in rows[:2] if r["buffer_released"])
                assert rest["reclaimed_bytes"]==(rest["eligible_at_threshold_bytes"] if rest["trim"] else 0)
                assert rest["restored"]==int(any(r["buffer_released"] for r in rows[:2]))
                assert gauge["before_disconnect_bytes"]==rest["after_bytes"]-rest["reclaimed_at_wake_bytes"]+(rows[-1]["width"]*rows[-1]["height"]*4 if rest["restored"] else 0)
                check_scratch_gauge(rows,mode["scratch_gauge"],gauge)
                continue
            rows,gauge=mode["rows"],mode.get("mapping_gauge")
            expected_bytes=sum(row["width"]*row["height"]*4 for row in rows)
            assert gauge and gauge["valid"] is True and gauge["closed"] is True and gauge["balanced"] is True
            assert gauge["owner"] == rows[0]["surface"] and gauge["mapped_bytes"] == 0
            assert gauge["before_disconnect_bytes"] == gauge["peak_mapped_bytes"] == expected_bytes
            assert gauge["acquired"] == gauge["released"] == len(rows)
            if mode["mode"] == "cpu-packet":
                check_scratch_gauge(rows, mode.get("scratch_gauge"), gauge)
            else:
                assert "scratch_gauge" not in mode
    assert result["weston_exit"] == 0 and result["socket_removed"] and result["owned_process_group_gone"]

def stage_cpu_core(source, out):
    # Same pin and exact shared header as the separately qualified #148 lane.
    pin = "0d07ddcf89721ce27cff19f8a346029fc0f28937"
    tree = sp.check_output(["git", "-C", str(source), "rev-parse", pin+":pkg/ui"], text=True).strip()
    if tree != "7111e3714d6d4dee768ee731dde412490493e1c9":
        raise RuntimeError("pinned CPU UI tree mismatch")
    stage = out / "cpu-stage"
    if SOURCE.parents[1] in stage.parents:
        raise RuntimeError("CPU stage must be outside the repository")
    stage.mkdir()
    for name in ("pkg/ui/mac/ui_types.h", "pkg/ui/ui_clips.h"):
        p = stage / name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(sp.check_output(["git", "-C", str(source), "show", pin+":"+name]))
    patch = SOURCE.parents[1] / "patches" / "blood-v0.0.22-win-cpu-tracer"
    patch_path = str(Path(str(patch)+".patch"))
    sp.run(["git", "apply", "--check", "--include=pkg/ui/ui_cpu_raster.h", patch_path], cwd=stage, check=True)
    sp.run(["git", "apply", "--include=pkg/ui/ui_cpu_raster.h", patch_path], cwd=stage, check=True)
    # Explicit filenames: the stem contains dots, not a file extension.
    manifest = Path(str(patch)+".after.sha256")
    expected = dict((rel, digest) for digest, rel in (line.split() for line in manifest.read_text().splitlines() if line.strip()))
    if sha(stage/"pkg/ui/ui_cpu_raster.h") != expected["pkg/ui/ui_cpu_raster.h"]:
        raise RuntimeError("staged CPU raster header hash mismatch")
    return stage/"pkg/ui"

def run_mode(binary,out,mode,trial,mapping_gauge,env):
    name=mode+(f"-trial-{trial}" if trial else "")
    try:
        cp = sp.run([str(binary), mode] + (["--mapping-gauge"] if mapping_gauge else []), env=env, capture_output=True, text=True, timeout=22 if trial else 12)
    except sp.TimeoutExpired as failure:
        (out / (name+".stdout")).write_bytes(failure.stdout or b"")
        (out / (name+".stderr")).write_bytes(failure.stderr or b"")
        return {"mode": mode, "trial": trial, "exit": None, "timed_out": True, "rows": []}
    (out / (name+".stdout")).write_text(cp.stdout)
    (out / (name+".stderr")).write_text(cp.stderr)
    row = {"mode": mode, "exit": cp.returncode,
           "rows": [json.loads(line) for line in cp.stdout.splitlines()]}
    if trial:row["trial"]=trial
    if mapping_gauge:
        prefix="MAPPING_GAUGE_JSON "
        tags=[line[len(prefix):] for line in cp.stderr.splitlines() if line.startswith(prefix)]
        try:
            row["mapping_gauge"]=json.loads(tags[0]) if len(tags)==1 else None
        except json.JSONDecodeError:
            row["mapping_gauge"]=None
        prefix="CPU_SCRATCH_GAUGE_JSON "
        tags=[line[len(prefix):] for line in cp.stderr.splitlines() if line.startswith(prefix)]
        if mode.startswith("cpu-packet") or tags:
            try:
                row["scratch_gauge"]=json.loads(tags[0]) if len(tags)==1 else None
            except json.JSONDecodeError:
                row["scratch_gauge"]=None
    if mode==HIDDEN:
        row["hidden"]=[json.loads(line.split(" ",1)[1]) for line in cp.stderr.splitlines() if line.startswith("HIDDEN_JSON ")]
    if mode.startswith("cpu-packet-idle-") or mode==HIDDEN:
        prefix="PROCESS_MEMORY_JSON "
        row["process_memory"]=[json.loads(line[len(prefix):]) for line in cp.stderr.splitlines() if line.startswith(prefix)]
        prefix="IDLE_RECLAIM_JSON "
        tags=[line[len(prefix):] for line in cp.stderr.splitlines() if line.startswith(prefix)]
        row["idle_reclaim"]=json.loads(tags[0]) if len(tags)==1 else None
    return row


def run_owned_batch(binary,out,runs,mapping_gauge,isolated,label,rows,receipt):
    runtime = Path(tempfile.mkdtemp(prefix="runtime-", dir=out))
    os.chmod(runtime, 0o700)
    socket = runtime / "vein125-owned"
    env = os.environ.copy()
    for key in ("DISPLAY", "WAYLAND_DISPLAY", "WAYLAND_SOCKET", "XAUTHORITY", "XDG_SESSION_TYPE"):
        env.pop(key, None)
    env.update(XDG_RUNTIME_DIR=str(runtime),WAYLAND_DISPLAY="vein125-owned",XDG_SESSION_TYPE="wayland")
    weston = None
    try:
        with (out / (label+".weston.log" if isolated else "weston.log")).open("wb") as log:
            weston = sp.Popen(["weston","--backend=headless","--renderer=pixman","--shell=kiosk-shell.so",
                               "--no-config","--idle-time=0","--socket=vein125-owned","--width=640","--height=480",
                               "--scale=1"], env=env, stdout=log, stderr=log, start_new_session=True)
            for _ in range(100):
                if socket.is_socket(): break
                if weston.poll() is not None: raise RuntimeError("owned Weston failed")
                time.sleep(.05)
            else:
                raise RuntimeError("owned Weston socket timeout")
            for mode,trial in runs:
                row=run_mode(binary,out,mode,trial,mapping_gauge,env)
                rows.append(row)
                if isolated and row["exit"] != 0:
                    raise RuntimeError("owned comparison mode failed")
    finally:
        if weston is not None:
            if weston.poll() is None:
                try: os.killpg(weston.pid,signal.SIGTERM)
                except ProcessLookupError: pass
                try: weston.wait(timeout=5)
                except sp.TimeoutExpired:
                    os.killpg(weston.pid,signal.SIGKILL)
                    weston.wait(timeout=5)
            receipt["weston_exit"]=weston.returncode
            receipt["socket_removed"]=not socket.exists()
            try:
                os.killpg(weston.pid,0)
                receipt["owned_process_group_gone"]=False
            except ProcessLookupError:
                receipt["owned_process_group_gone"]=True
            except PermissionError:
                receipt["owned_process_group_gone"]=False
            if receipt["owned_process_group_gone"] and not receipt["socket_removed"]:
                # Only the fresh private runtime socket and lock. Preserve NO-GO receipt.
                if socket.is_socket(): socket.unlink()
                lock=runtime / "vein125-owned.lock"
                if lock.is_file(): lock.unlink()
                receipt["manual_owned_socket_cleanup"]=not socket.exists()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--out", type=Path, required=True, help="new output directory; never overwrites")
    ap.add_argument("--build-only", action="store_true")
    ap.add_argument("--mapping-gauge", action="store_true", help="opt in to owned client mapping accounting")
    ap.add_argument("--idle-compare", action="store_true", help="three matched long-idle trials of no trim, 2s, 10s")
    ap.add_argument("--idle-reclaim", action="store_true", help="opt-in 2s visible-idle control/reclaim and fresh redraw")
    ap.add_argument("--cpu-core-source", type=Path, help="existing pinned Blood Git source; opt-in actual CPU packet witness")
    ap.add_argument("--protocol-root", type=Path, default=Path("/usr/share/wayland-protocols/stable"))
    ap.add_argument("--hidden-reclaim", action="store_true", help="three private Weston trials with three unmap/remap cycles")
    args = ap.parse_args()
    isolated = args.idle_compare or args.hidden_reclaim
    if args.hidden_reclaim and (args.idle_reclaim or args.idle_compare):
        ap.error("run hidden restore separately from visible idle")
    if (args.idle_reclaim or isolated) and not (args.mapping_gauge and args.cpu_core_source):
        ap.error("idle fixture requires --mapping-gauge and --cpu-core-source")
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    cc = os.environ.get("CC", "cc")
    protocol = args.protocol_root.resolve()
    common = [cc, "-std=c11", "-Wall", "-Wextra", "-Werror"]
    cpu_flags, cpu_libs = [], []
    cpu_packet = args.cpu_core_source is not None
    cpu_headers = {}
    if cpu_packet:
        ui = stage_cpu_core(args.cpu_core_source.resolve(), out)
        cpu_flags = ["-DVEIN125_CPU_PACKET", "-I", str(ui)]
        cpu_libs = ["-lm"]
        sp.run(common + ["-O2", "-I", str(ui), str(SOURCE/"cpu_packet_test.c"), "-lm", "-o", str(out/"cpu_packet_test")], check=True)
        cpu_stdout = sp.check_output([str(out/"cpu_packet_test")], text=True, timeout=5)
        if cpu_stdout.strip() != "WAYLAND_CPU_PACKET_ORACLE_OK frames=2 pixels=1890 atomic_refusal=1":
            raise RuntimeError("CPU packet pure receipt mismatch")
        (out/"cpu_packet.stdout").write_text(cpu_stdout)
        cpu_headers = {name: sha(ui/name) for name in ("mac/ui_types.h", "ui_clips.h", "ui_cpu_raster.h")}
    sp.run(common + ["-pedantic", str(SOURCE / "receipt_test.c"), "-o", str(out / "receipt_test")], check=True)
    pure = sp.check_output([str(out / "receipt_test")], text=True, timeout=5)
    (out / "pure.stdout").write_text(pure)
    print(pure.rstrip())
    sp.run(common + ["-pedantic", str(SOURCE/"content_admission_test.c"), "-o", str(out/"content_admission_test")], check=True)
    admission = sp.check_output([str(out/"content_admission_test")], text=True, timeout=5)
    if admission.strip() != "WAYLAND_CONTENT_ADMISSION_OK slot_cases=64 identity_and_state=1":
        raise RuntimeError("content owner admission receipt mismatch")
    (out/"content_admission.stdout").write_text(admission)
    sp.run(common + ["-pedantic", str(SOURCE/"mapping_gauge_test.c"), "-o", str(out/"mapping_gauge_test")], check=True)
    gauge_stdout=sp.check_output([str(out/"mapping_gauge_test")], text=True, timeout=5)
    if gauge_stdout.strip()!="WAYLAND_MAPPING_GAUGE_OK real_maps=6 owners=2 stale_duplicate_overflow=1 failure_retained=1 disabled=1":
        raise RuntimeError("mapping gauge receipt mismatch")
    (out/"mapping_gauge.stdout").write_text(gauge_stdout)
    if args.idle_reclaim or isolated:
        sp.run(common+["-pedantic",str(SOURCE/"idle_reclaim_test.c"),"-o",str(out/"idle_reclaim_test")],check=True)
        pure=sp.check_output([str(out/"idle_reclaim_test")],text=True,timeout=5)
        assert pure.strip()=="WAYLAND_IDLE_RECLAIM_OK cases=8192 accepted=1"
        (out/"idle_reclaim.stdout").write_text(pure)
    xmls = [protocol / "xdg-shell/xdg-shell.xml", protocol / "presentation-time/presentation-time.xml"]
    generated = []
    for xml in xmls:
        stem = xml.stem
        header = out / (stem + "-client-protocol.h")
        code = out / (stem + "-protocol.c")
        sp.run(["wayland-scanner", "client-header", str(xml), str(header)], check=True)
        sp.run(["wayland-scanner", "private-code", str(xml), str(code)], check=True)
        generated.append(str(code))
    flags = sp.check_output(["pkg-config", "--cflags", "--libs", "wayland-client"], text=True).split()
    binary = out / "presentation_fixture"
    sp.run(common + cpu_flags + ["-pthread", "-O2", "-I", str(out), str(SOURCE / "presentation_fixture.c")] +
           generated + flags + cpu_libs + ["-o", str(binary)], check=True)
    geometry = sp.check_output([str(binary), "geometry-test"], text=True, timeout=5)
    if geometry.strip() != "WAYLAND_INVALID_BACKING_REVOKED":
        raise RuntimeError("invalid backing retained display authority")
    (out / "geometry.stdout").write_text(geometry)
    print(geometry.rstrip())
    metadata = {"binary_sha256": sha(binary), "protocol_sha256": {p.name: sha(p) for p in xmls},
                "source_sha256": {p.name: sha(p) for p in (SOURCE/"receipt125.h",SOURCE/"receipt_test.c",SOURCE/"presentation_fixture.c",SOURCE/"process_memory.h",SOURCE/"content_admission_test.c", SOURCE/"mapping_gauge_test.c", SOURCE/"scratch_receipt_test.py", SOURCE/"run_fixture.py")}}
    native = SOURCE.parents[1]/"host_linux/native"
    metadata["content_owner_sha256"] = {name: sha(native/name) for name in ("wayland_content_commit.h","wayland_content_admission.h","wayland_content_receipt.h","wayland_mapping_gauge.h")}
    if cpu_packet:
        metadata["cpu_core_headers_sha256"] = cpu_headers
        metadata["source_sha256"].update({name: sha(SOURCE/name) for name in ("cpu_packet.h","cpu_packet_test.c")})
    if args.idle_reclaim or isolated:
        metadata["source_sha256"].update({name:sha(SOURCE/name) for name in ("idle_reclaim.h","idle_reclaim_test.c")})
    (out / "build.json").write_text(json.dumps(metadata, indent=2) + "\n")
    if args.build_only:
        return
    modes=["presented","no-feedback","destroy"]+(["cpu-packet"] if cpu_packet else [])
    if args.idle_reclaim:modes+=["cpu-packet-idle-control","cpu-packet-idle-reclaim"]
    runs=[(mode,0) for mode in modes]
    if args.idle_compare:
        # Each trial has a fresh owned compositor; rotation avoids order confounding.
        runs += [(IDLE_COMPARE[(i+trial-1)%3],trial) for trial in (1,2,3) for i in range(3)]
        resource.setrlimit(resource.RLIMIT_CORE,(0,0))
    if args.hidden_reclaim:
        runs += [(HIDDEN,trial) for trial in (1,2,3)]
    result = {"environment": "WSL/Linux isolated Weston headless Pixman, not physical output", "modes": []}
    if isolated:
        result["compositor_scope"]="one owned compositor per mode"
    receipts=[]
    try:
        batches=[[run] for run in runs] if isolated else [runs]
        for batch in batches:
            mode,trial=batch[0]
            label=mode+(f"-trial-{trial}" if trial else "")
            receipt={}
            begin=len(result["modes"])
            try:
                run_owned_batch(binary,out,batch,args.mapping_gauge,isolated,label,result["modes"],receipt)
            finally:
                receipts.append(receipt)
                if isolated:
                    for row in result["modes"][begin:]:
                        row["compositor"]=receipt
            check_owned_compositor(receipt)
    finally:
        if isolated: result["compositor_receipts"]=receipts
        result["weston_exit"]=next((r["weston_exit"] for r in receipts if r.get("weston_exit") != 0),0) if receipts and all("weston_exit" in r for r in receipts) else None
        result["socket_removed"]=bool(receipts) and all(r.get("socket_removed") is True for r in receipts)
        result["owned_process_group_gone"]=bool(receipts) and all(r.get("owned_process_group_gone") is True for r in receipts)
        (out / "native_report.json").write_text(json.dumps(result, indent=2)+"\n")
        print(json.dumps(result, indent=2))
    check_report(result,cpu_packet,args.mapping_gauge,args.idle_reclaim,args.idle_compare,args.hidden_reclaim)

if __name__ == "__main__":
    main()
