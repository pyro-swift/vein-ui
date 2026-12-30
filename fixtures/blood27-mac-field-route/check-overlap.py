"""Check both complete, PID-targeted E01 traces. Missing overlap is inconclusive."""
import argparse
from pathlib import Path
import re


def require(condition, reason):
    if not condition:
        raise SystemExit(f"Incomplete or unexpected E01 trace: {reason}")


def check(profile, log, baseline):
    # One child per trial. Its AX result precedes the captured child log.
    ax, _, trace = log.partition("\n")
    require(ax.startswith(f"{profile} 120 0 ["), profile)
    require(trace.count("KEY ts=") == 13 and trace.count("ROUTE kind=7 ") == 6, "key count")
    inserts = re.findall(r"INSERT ts=(\d+) len=1 accepted=1 composed=0 fixture_r=(\d)", trace)
    pops = re.findall(r"POP len=1 fixture_r=(\d)", trace)
    require(trace.count("INSERT ts=") == trace.count("POP len=") == 7, "extra or missing commits")
    require([flag for _, flag in inserts] == pops == list("0010010"), "insert or FIFO order")
    decisions = re.findall(r"(ROUTE|DENY) kind=16 t=(\d+) ", trace)
    require([ts for ts, _ in inserts] == [ts for _, ts in decisions], "admission order")

    # The second r was produced while the unrelated sampling frame was outstanding.
    ts = inserts[5][0]
    before, _, after = trace.partition(f"INSERT ts={ts} ")
    arm = re.search(r"REFRESH len=5 [^\n]+\n[^\n]+ ARM at=(\d+)\nKEY ts=\d+\n$", before)
    display = re.search(r"DISPLAY presented=(\d+)", after)
    require(arm and display and int(arm[1]) < int(ts) < int(display[1]), "no measured overlap")
    actions = [action for action, _ in decisions]
    expected = ["ROUTE"] * 7
    if baseline:
        expected[5] = "DENY"
        require(f"DENY kind=16 t={ts} presented=0 identity=true pending=true focused=true" in after,
                "refusal requires a pending receipt with identity and focus")
    require(actions == expected, f"{profile} admission {actions}")
    edits = 7 if baseline else 8
    lengths = [str(i) for i in range(1, edits + 1)]
    require(re.findall(r" EDIT len=(\d+)", trace) == lengths, "editor callbacks")
    queries = re.findall(r" QUERY len=(\d+) rev=(\d+) tick=\d+ complete=(\w+) target=(\w+)", trace)
    require([(row[0], row[1]) for row in queries] == [(n, str(int(n) + 1)) for n in lengths],
            "query history")
    require(queries[-1][2:] == (("false", "true") if baseline else ("true", "false")), "final query")
    require(ax.endswith(" match false read Worke 0" if baseline else " match true read Worker 0"),
            "independent AXValue")
    print(f"{profile} arm={arm[1]} insert={ts} display={display[1]} edits={edits} {ax.split('] ')[-1]}")


parser = argparse.ArgumentParser()
parser.add_argument("log", type=Path)
parser.add_argument("--baseline", action="store_true", help="require the recorded failure on each profile")
args = parser.parse_args()
parts = re.split(r"^result ", args.log.read_text(), flags=re.MULTILINE)
require(len(parts) == 3 and not parts[0].strip(), "expected exactly two children")
for profile, item in zip(("ordinary", "outline"), parts[1:]):
    check(profile, item, args.baseline)
