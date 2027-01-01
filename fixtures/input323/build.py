"""Build one input control in an isolated staging directory."""
import argparse
import json
import shutil
import subprocess
from pathlib import Path


HERE = Path(__file__).resolve().parent
PINS = {
    "blood": "5efea40fba346e8f81540ba851b9c5e12fbde042",
    "rune": "a9c429fe8c2e4815d49437b196edeb5909c634c6",
    "gpui": "17109f07a5a7f75b484de73404341b40497c957a",
}


def build_rust(name, source, dest, explicit):
    crates = source / "crates"
    deps = (f'rune-core = {{ path = "{crates}/rune-core", default-features = false }}\n'
            f'rune = {{ path = "{crates}/rune", default-features = false, '
            'features = ["text-system-core", "direct-metal", "text-edit", "a11y-tree", "accessibility"] }'
            if name == "rune" else
            f'unicode-segmentation = "1"\ngpui = {{ path = "{crates}/gpui" }}\n'
            f'gpui_platform = {{ path = "{crates}/gpui_platform", features = ["runtime_shaders"] }}')
    (dest / "Cargo.toml").write_text(f"""[package]
name = "input323-{name}"
version = "0.1.0"
edition = "2024"

[dependencies]
{deps}
""")
    shutil.copy(source / "Cargo.lock", dest)
    (dest / "src").mkdir(exist_ok=True)
    prefix = ""
    if name == "gpui":
        example = (crates / "gpui/examples/input.rs").read_text()
        prefix = example[example.index("use std::ops"):example.index("struct InputExample")]
    program = (HERE / f"{name}.rs").read_text()
    if explicit:
        # Keep the primary Rune source identical to the baseline trial.
        assert program.count(".focusable(true)") == 1
        program = program.replace(".focusable(true)", ".focusable(true).tab_always(true).press_on_return()")
    (dest / "src/main.rs").write_text(prefix + program)
    subprocess.run(["clang", "-fobjc-arc", "-c", HERE / "driver.m", "-o", dest / "driver.o"], check=True)
    subprocess.run(["cargo", "rustc", "--release", "--", "-C", f"link-arg={dest}/driver.o",
                    "-C", "link-arg=-framework", "-C", "link-arg=Cocoa"], cwd=dest, check=True)


def build_blood(compiler, source, dest):
    packages = ["ui", "ui/app", "ui/authority", "ui/doc", "ui/handoff", "ui/render_plan",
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
    shutil.copy(HERE / "input.blood", sample)
    shutil.copy(HERE / "driver.m", sample)
    subprocess.run([compiler.resolve(), "--db", dest / "db", "build", "input323.main",
                    "-o", dest / "input323-blood"], cwd=dest, check=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("name", choices=PINS)
    parser.add_argument("checkout", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--compiler", type=Path)
    parser.add_argument("--explicit-buttons", action="store_true")
    args = parser.parse_args()
    if args.explicit_buttons and args.name != "rune":
        parser.error("--explicit-buttons applies only to Rune")
    source = args.checkout.resolve()
    rev = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=source, text=True).strip()
    if rev != PINS[args.name] or subprocess.check_output(["git", "status", "--porcelain"], cwd=source):
        parser.error(f"need clean {args.name} at {PINS[args.name]}")
    dest = args.out.resolve() / args.name
    dest.mkdir(parents=True, exist_ok=True)
    if args.name == "blood":
        if not args.compiler:
            parser.error("provide --compiler for Blood")
        build_blood(args.compiler, source, dest)
    else:
        build_rust(args.name, source, dest, args.explicit_buttons)


if __name__ == "__main__":
    main()
