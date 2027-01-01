"""Build one list control in an isolated staging directory."""
import argparse
import json
import shutil
import subprocess
from pathlib import Path

from trace import workload

HERE = Path(__file__).resolve().parent
PINS = {
    "blood": "5efea40fba346e8f81540ba851b9c5e12fbde042",
    "rune": "a9c429fe8c2e4815d49437b196edeb5909c634c6",
    "gpui": "17109f07a5a7f75b484de73404341b40497c957a",
}


def build_rust(name, source, dest, steps):
    crates = source / "crates"
    deps = (f'rune-core = {{ path = "{crates}/rune-core", default-features = false }}\n'
            f'rune = {{ path = "{crates}/rune", default-features = false, '
            'features = ["text-system-core", "direct-metal", "flat-core"] }'
            if name == "rune" else
            f'gpui = {{ path = "{crates}/gpui" }}\n'
            f'gpui_platform = {{ path = "{crates}/gpui_platform", features = ["runtime_shaders", "font-kit"] }}')
    (dest / "Cargo.toml").write_text(f"""[package]
name = "list320-{name}"
version = "0.1.0"
edition = "2024"

[dependencies]
{deps}
""")
    shutil.copy(source / "Cargo.lock", dest)
    (dest / "src").mkdir(exist_ok=True)
    (dest / "src/main.rs").write_text(
        f"const STEPS: &[(usize, usize, usize, usize)] = &{steps};\n"
        + (HERE / "list.rs").read_text() + (HERE / f"{name}.rs").read_text())
    subprocess.run(["clang", "-fobjc-arc", "-c", HERE / "driver.m", "-o", dest / "driver.o"], check=True)
    subprocess.run(["cargo", "rustc", "--release", "--", "-C", f"link-arg={dest}/driver.o",
                    "-C", "link-arg=-framework", "-C", "link-arg=Cocoa"], cwd=dest, check=True)


def steps():
    trace = workload()
    return [(e["offset"] // trace["row_height"], e["height"] // trace["row_height"], e["selected"], e["value"])
             for e in trace["events"] if e["action"] in ("open", "scroll", "update", "resize", "select")]


def write_blood_steps(sample, steps):
    with (sample / "steps.blood").open("w") as out:
        print("namespace list320", file=out)
        print(f"pub const STEPS: u64 = {len(steps)}u64", file=out)
        for name, values in zip(["START", "COUNT", "SELECTED", "VALUE"], zip(*steps)):
            array = ", ".join(f"{value}u64" for value in values)
            print(f"pub const {name}: [u64; {len(steps)}] = [{array}]", file=out)


def build_blood(compiler, source, dest, steps):
    packages = ["ui", "ui/authority", "ui/doc", "ui/handoff", "ui/render_plan",
                "ui/tokens", "abi", "color", "gpu", "motion"]
    for pkg in packages:
        if "/" not in pkg:
            shutil.copytree(source / "pkg" / pkg, dest / "pkg" / pkg,
                            dirs_exist_ok=True, ignore=shutil.ignore_patterns("kit", "examples"))
    members = ["pkg/" + pkg for pkg in packages] + ["sample"]
    (dest / "workspace.blood").write_text("Workspace { members: " + json.dumps(members) + " }")
    sample = dest / "sample"
    sample.mkdir(exist_ok=True)
    shutil.copy(HERE / "package.blood", sample)
    shutil.copy(HERE / "list.blood", sample)
    shutil.copy(HERE / "driver.m", sample)
    write_blood_steps(sample, steps)
    subprocess.run([compiler.resolve(), "--db", dest / "db", "build", "list320.main",
                    "-o", dest / "list320-blood"], cwd=dest, check=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("name", choices=PINS)
    parser.add_argument("checkout", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--compiler", type=Path)
    args = parser.parse_args()
    source = args.checkout.resolve()
    rev = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=source, text=True).strip()
    if rev != PINS[args.name] or subprocess.check_output(["git", "status", "--porcelain"], cwd=source):
        parser.error(f"need clean {args.name} at {PINS[args.name]}")
    dest = args.out.resolve() / args.name
    dest.mkdir(parents=True, exist_ok=True)
    trace = workload()
    print(args.name, rev, trace["digest"], flush=True)
    if args.name == "blood":
        if not args.compiler:
            parser.error("provide --compiler for Blood")
        build_blood(args.compiler, source, dest, steps())
    else:
        build_rust(args.name, source, dest, steps())


if __name__ == "__main__":
    main()
