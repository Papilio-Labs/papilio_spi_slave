#!/usr/bin/env python3
"""Run every tb_*.v in this folder with Icarus Verilog and report PASS/FAIL.

A testbench passes when vvp exits cleanly, prints no ERROR / FAIL / TIMEOUT line and
prints a line containing "PASS". Gateware sources come from ../../gateware (all *.v)
plus EXTRA_SOURCES. Icarus is found through OSS_CAD_SUITE, PATH or C:/oss-cad-suite.

Usage: python run_all_sims.py
"""
import glob
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
GATEWARE = HERE.parent.parent / "gateware"
EXTRA_SOURCES = []  # extra files, relative to this folder


def find_tool(name):
    roots = [os.environ.get("OSS_CAD_SUITE"), "C:/oss-cad-suite", "/opt/oss-cad-suite"]
    for root in roots:
        if root and (Path(root) / "bin").is_dir():
            os.environ["PATH"] = os.pathsep.join(
                [str(Path(root) / "bin"), str(Path(root) / "lib"), os.environ["PATH"]])
            break
    found = shutil.which(name)
    if not found:
        sys.exit(f"{name} not found. Set OSS_CAD_SUITE or add Icarus Verilog to PATH.")
    return found


def run(tb, iverilog, vvp, tmp):
    out = Path(tmp) / (tb.stem + ".vvp")
    srcs = [str(tb)] + sorted(glob.glob(str(GATEWARE / "*.v"))) + [str((HERE / e).resolve()) for e in EXTRA_SOURCES]
    c = subprocess.run([iverilog, "-g2012", "-o", str(out)] + srcs, capture_output=True, text=True, cwd=tmp)
    if c.returncode != 0:
        print(c.stdout + c.stderr)
        return False
    r = subprocess.run([vvp, str(out)], capture_output=True, text=True, cwd=tmp, timeout=300)
    text = r.stdout + r.stderr
    bad = any(k in text for k in ("ERROR", "FAIL", "TIMEOUT"))
    ok = r.returncode == 0 and not bad and "PASS" in text
    if not ok:
        print(text)
    return ok


def main():
    iverilog, vvp = find_tool("iverilog"), find_tool("vvp")
    tbs = sorted(HERE.glob("tb_*.v"))
    if not tbs:
        print("No testbenches found")
        return 1
    results = []
    with tempfile.TemporaryDirectory() as tmp:
        for tb in tbs:
            ok = run(tb, iverilog, vvp, tmp)
            results.append((tb.name, ok))
            print(("[PASS] " if ok else "[FAIL] ") + tb.name)
    failed = sum(1 for _, ok in results if not ok)
    print(f"Total: {len(results)} | Passed: {len(results) - failed} | Failed: {failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
