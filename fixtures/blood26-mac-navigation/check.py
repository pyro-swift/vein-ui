"""Join independent Runner outcomes to the receipt tracer, scoped to one live session."""

import sys
from pathlib import Path

# This is a counterexample. A change to observed losses requires reviewing the decision.
CASES = {
    # name          posted   stock             receipts          probe
    "paint":        (1,      (1, 0, 0),        (0, 0, 0),        (1, 0, 0)),
    "paint-burst":  (3,      (3, 0, 0),        (0, 0, 0),        (1, 0, 0)),
    "rebuild":      (1,      (1, 0, 0),        (0, 0, 0),        (0, 0, 0)),
    "burst":        (3,      (3, 0, 0),        (0, 0, 0),        (0, 0, 0)),
    "settled":      (3,      (3, 0, 0),        (3, 0, 0),        (3, 0, 0)),
    "rebind":       (1,      (0, 1, 0),        (0, 0, 0),        (0, 0, 0)),
    "move":         (1,      (1, 0, 0),        (0, 0, 0),        (0, 0, 0)),
    "transfer":     (1,      (0, 0, 1),        (0, 0, 0),        (0, 0, 0)),
    "retire":       (1,      (0, 0, 0),        (0, 0, 0),        (0, 0, 0)),
    "blur":         (1,      (1, 0, 0),        (0, 0, 0),        (0, 0, 0)),
    "resize":       (1,      (1, 0, 0),        (0, 0, 0),        (0, 0, 0)),
}
FRESH = {"rebind": (0, 1, 0), "transfer": (0, 0, 1), "retire": (1, 0, 0)}
OVERLAP = {"paint", "paint-burst", "rebuild", "burst", "rebind", "move"}


def counts(fields):
    return tuple(fields[key] for key in ("first", "changed", "second"))


def check(profile, path):
    index = {"stock": 1, "ws": 2, "probe": 3}[profile]
    traced = profile != "stock"
    sessions = []
    devices = set()
    open_trial = False
    inbox = None
    for line in path.read_text().splitlines():
        tag, *tokens = line.split()
        fields = dict(token.split("=", 1) for token in tokens if "=" in token)
        f = {key: int(value) for key, value in fields.items() if value.isdigit()}
        if tag == "Session":
            assert inbox is None and not open_trial
            inbox = fields["inbox"]
            frames = {}
            done = []
        elif tag == "VEIN_FRAME":
            assert traced and fields["source"] == "presentedTime" and fields["backend"] == "metal"
            assert min(f[key] for key in ("window", "device", "layer", "rev", "serial", "presented_ns", "backing")) > 0
            if frames:
                previous = frames[max(frames)]
                for key in ("window", "device", "backing"):
                    assert f[key] == previous[key], line
                for key in ("rev", "serial", "presented_ns"):
                    assert f[key] > previous[key], line
            else:
                assert f["device"] not in devices
                devices.add(f["device"])
            frames[f["rev"]] = f
        elif tag == "Trial":
            assert not open_trial and fields["inbox"] == inbox
            case = fields["name"]
            open_trial = True
            post = poll = result = None
        elif tag == "Post":
            assert open_trial and post is None
            post = f
            assert min(f["window"], f["gen"], f["rev"]) > 0
            assert f["n"] == CASES[case][0] and f["end"] >= f["start"] > 0
            if traced:
                assert f["rev"] == max(frames)
                shown = frames[f["rev"]]
                assert shown["window"] == f["window"] and shown["presented_ns"] <= f["start"]
                assert (f["latest"] > f["rev"]) == (case in OVERLAP)
        elif tag == "Poll":
            assert open_trial and post and poll is None
            poll = f
            assert counts(f) == CASES[case][index], (profile, case, line)
            if traced and case in OVERLAP:
                assert f["rev"] == post["rev"] and f["latest"] == post["latest"], line
                assert f["rev"] == max(frames)
            assert (f["gen"] != post["gen"]) == (case in ("transfer", "retire"))
        elif tag == "Result":
            assert open_trial and poll and result is None
            result = f
            assert counts(f) == counts(poll) and f["gen"] == poll["gen"], line
            if traced:
                assert f["rev"] == max(frames)
                assert (frames[f["rev"]]["layer"] != shown["layer"]) == (case == "resize")
                if case in OVERLAP:
                    accepted = frames[post["latest"]]
                    assert accepted["presented_ns"] > post["end"], line
                    assert accepted["layer"] == shown["layer"]
            done.append(case)
            open_trial = case in FRESH
        elif tag == "Fresh":
            assert open_trial and result and counts(f) == FRESH[case]
            assert (f["gen"] != result["gen"]) == (case == "retire")
            assert (f["gen"] == post["gen"]) == (case == "rebind")
            if traced:
                assert frames[f["rev"]]["presented_ns"] <= f["start"]
            open_trial = False
        elif tag == "Closed":
            assert not open_trial and done == list(CASES)
            assert f == {"queued": 1, "delivered": 0, "stale": 0}
            sessions.append(inbox)
            inbox = None
    assert inbox is None
    assert sessions == ["false", "true"] and not open_trial
    print(f"{profile} {len(CASES)*2} trials, {len(FRESH)*2} fresh controls, {len(sessions)} closed")


if __name__ == "__main__":
    if not __debug__:
        raise SystemExit("Run the evidence checker without Python optimization.")
    for profile in ("stock", "ws", "probe"):
        check(profile, Path(sys.argv[1]) / (profile + ".log"))
