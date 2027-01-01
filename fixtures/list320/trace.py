"""Portable logical list workload for #320 and #324."""
import argparse
import hashlib
import json
import sys


def canonical(data):
    return json.dumps(data, sort_keys=True, separators=(",", ":"), allow_nan=False)


def workload():
    events = []
    state = dict(width=720, height=480, selected=3, offset=0, value=0, visible=True)

    def event(ms, action, **changes):
        state.update(changes)
        events.append(dict(ms=ms, action=action, **state))

    event(0, "open")
    event(2000, "idle")
    event(7000, "live")
    for tick in range(1, 6):
        event(7000 + 1000 * tick, "update", value=tick)
    for step, offset in enumerate((24, 240, 2400, 24000, 120000, 239400)):
        event(13000 + 500 * step, "scroll", offset=offset)
    event(16000, "resize", width=640, height=600)
    event(17000, "resize", width=720, height=480)
    event(18000, "scroll", offset=239520)
    event(19000, "select", selected=9999)
    event(20000, "hide", visible=False)
    event(21000, "restore", visible=True)
    event(22000, "end")
    data = dict(version=1, rows=[f"Row {key:05}" for key in range(1, 10001)],
                row_height=24, overscan=0, font="Arial", font_size=14,
                markers=["-", ">"], label="{marker} {row}  Value {value}", events=events)
    data["digest"] = hashlib.sha256(canonical(data).encode("ascii")).hexdigest()
    return data


def expected(trace):
    checkpoints = []
    for e in trace["events"]:
        start = e["offset"] // trace["row_height"]
        stop = start + e["height"] // trace["row_height"]
        labels = [
            trace["label"].format(marker=trace["markers"][key == e["selected"]],
                                  row=trace["rows"][key - 1], value=e["value"])
            for key in range(start + 1, stop + 1) if e["visible"]
        ]
        checkpoints.append(dict(e, first=start + 1 if labels else None,
                                last=stop if labels else None, labels=labels,
                                updates=e["value"]))
    return dict(digest=trace["digest"], checkpoints=checkpoints)


def check(observed, reference):
    if not isinstance(observed, dict) or observed.get("digest") != reference["digest"]:
        sys.exit("workload digest mismatch")
    actual = observed.get("checkpoints")
    if not isinstance(actual, list):
        sys.exit("missing checkpoints")
    for index, point in enumerate(reference["checkpoints"]):
        if index >= len(actual) or canonical(actual[index]) != canonical(point):
            sys.exit(f"checkpoint {index} mismatch")
    if len(actual) != len(reference["checkpoints"]):
        sys.exit("extra checkpoint")
    print("Logical checkpoints agree. Display and timings require independent evidence.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["export", "expected", "check"])
    args = parser.parse_args()
    trace = workload()
    if args.action == "check":
        check(json.load(sys.stdin), expected(trace))
    else:
        print(canonical(trace if args.action == "export" else expected(trace)))
