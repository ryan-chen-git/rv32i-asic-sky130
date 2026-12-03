#!/usr/bin/env python3
"""Build and score a design using full riscv_top RTL cycle runs and post-route benchmark power."""

import argparse
import csv
import gzip
import json
import math
import os
from pathlib import Path
import re
from statistics import geometric_mean
import subprocess
import sys
import zipfile


ROOT = Path(__file__).resolve().parents[1]
MODULE = "chip_top"
INNOVUS = "/share/instsww/cadence/INNOVUS231/bin/innovus"
FOM_SCALE = 1e7
NUMBER = r"[-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?"
PASSED = re.compile(r"^\*\*\* PASSED \*\*\* .* after ([1-9]\d*) simulation cycles$", re.M)


def positive(value, description):
    if not math.isfinite(value) or value <= 0:
        raise ValueError(f"{description} must be positive and finite, got {value}")
    return value


def read_timing(par_dir, module):
    reports = par_dir / "timingReports"
    slacks = {}
    for mode, suffix in (("setup", ""), ("hold", "_hold")):
        report = reports / f"{module}_postRoute{suffix}.summary.gz"
        with gzip.open(report, "rt") as source:
            summary = source.read()
        slack = re.search(rf"\|\s*WNS \(ns\):\s*\|\s*({NUMBER})\s*\|", summary)
        violations = re.search(r"\|\s*Violating Paths:\s*\|\s*(\d+)\s*\|", summary)
        if not slack or not violations:
            raise ValueError(f"Missing {mode} timing summary in {report}")
        slacks[mode] = float(slack[1])
        if slacks[mode] < 0 or int(violations[1]) > 0:
            raise ValueError(f"Negative post-route {mode} slack ({slacks[mode]:g} ns) in {report}")

    sdc = par_dir / "clock_constraints_fragment.sdc"
    clocks = re.findall(r"^\s*create_clock\s+[^\n]+", sdc.read_text(), re.M)
    period = re.search(rf"\s-period\s+({NUMBER})(?=\s|$)", clocks[0]) if len(clocks) == 1 else None
    if not period:
        raise ValueError(f"Expected one clock constraint with a period in {sdc}")
    positive(float(period[1]), "Clock period")
    return period[1], slacks


def read_area(checkpoint, module, run_dir, innovus):
    if not checkpoint.exists():
        raise FileNotFoundError(f"Missing post-route checkpoint {checkpoint}")
    run_dir.mkdir(parents=True, exist_ok=True)
    report = run_dir / "area.rpt"
    with report.open("w") as output:
        result = subprocess.run(
            [innovus, "-common_ui", "-no_gui", "-files", str(ROOT / "scripts/get_post_route_area.tcl")],
            cwd=run_dir, env={**os.environ, "FOM_POST_ROUTE_DB": str(checkpoint)},
            stdout=output, stderr=subprocess.STDOUT,
        )
    area = re.search(rf"^\s*{re.escape(module)}\s+\d+\s+({NUMBER})\s*$", report.read_text(), re.M)
    if result.returncode or not area:
        raise ValueError(f"Innovus did not produce a top-level area in {report}")
    return positive(float(area[1]), "Post-route area")


def read_benchmarks(run_dir, benchmark_sizes, power_view):
    cycles = {}
    for benchmark in benchmark_sizes:
        report = run_dir / "rtl-full" / f"{benchmark}.out"
        output = report.read_text()
        passes = PASSED.findall(output)
        if len(passes) != 1 or re.search(r"^\*\*\* FAILED \*\*\*", output, re.M):
            raise ValueError(f"Full benchmark {benchmark} did not pass cleanly. See {report}")
        cycles[benchmark] = int(passes[0])

    report = run_dir / "par" / "summary.csv"
    with report.open(newline="") as source:
        rows = [row for row in csv.DictReader(source) if row["test"] in cycles]
    if power_view is None:
        setup_views = {row["view"] for row in rows if row["view"].endswith(".setup_view")}
        if len(setup_views) != 1:
            raise ValueError(f"Expected one setup power view in {report}. Specify --power-view.")
        power_view, = setup_views

    power = {}
    for row in rows:
        if row["view"] != power_view:
            continue
        benchmark = row["test"]
        size = benchmark_sizes[benchmark]
        if benchmark in power or row["size"] != size or int(row["cycles"] or "0") <= 0:
            raise ValueError(f"Expected one passing {size} power result for {benchmark} in {report}")
        power[benchmark] = positive(float(row["total_mw"] or "nan"), f"{benchmark} power")
    missing = [benchmark for benchmark in benchmark_sizes if benchmark not in power]
    if missing:
        raise ValueError(f"Missing power results for {', '.join(missing)} in view {power_view}")
    return cycles, power, power_view


def write_submission(path, fom, frequency, cycles, area, power, view):
    results = {
        "score": 1.0,
        "output": f"FOM: {fom:.9g} (power view {view})",
        "leaderboard": [
            {"name": "Frequency (MHz)", "value": frequency},
            {"name": "GM Cycles", "value": cycles, "order": "asc"},
            {"name": "Post-Route Area (um^2)", "value": area, "order": "asc"},
            {"name": "GM Power (mW)", "value": power, "order": "asc"},
            {"name": "FOM", "value": fom},
        ],
    }
    path.mkdir(parents=True, exist_ok=True)
    result_file = path / "results.json"
    result_file.write_text(json.dumps(results, indent=2) + "\n")
    with zipfile.ZipFile(path / "results.zip", "w", zipfile.ZIP_DEFLATED) as output:
        output.write(result_file, arcname=result_file.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--obj-dir", type=Path, help="Hammer build directory (default: build/)")
    parser.add_argument("--power-view", help="Voltus analysis view (defaults to the setup view)")
    parser.add_argument("--innovus-bin", default=os.environ.get("INNOVUS_BIN", INNOVUS))
    parser.add_argument("--submission-path", "--submission_path", type=Path,
                        default=ROOT / ".submission")
    args = parser.parse_args()

    module = MODULE
    obj_dir = (args.obj_dir or ROOT / "build").resolve()
    run_dir = obj_dir / "fom"
    par_dir = obj_dir / "par-rundir"
    make = ["make", "--no-print-directory", "-j1", f"OBJ_DIR={obj_dir}",
            f"POWER_TESTS_DIR={run_dir}"]

    try:
        par_output = par_dir / "par-output-full.json"
        if not par_output.is_file():
            print(f"Preparing post-route design in {obj_dir}.", flush=True)
        subprocess.run(make + ["-s", "par-ready"], cwd=ROOT, check=True)
        if not par_output.is_file():
            raise FileNotFoundError(f"Place-and-route finished without producing {par_output}")

        checkpoint = par_dir / "post_write_design"
        if not checkpoint.is_dir():
            checkpoint = par_dir / f"{module}_FINAL"
        make.append(f"POWER_PAR_CHECKPOINT={checkpoint}")
        period, slacks = read_timing(par_dir, module)
        frequency = 1000 / float(period)
        make.append(f"power_sim_clock_period={period}")
        print(f"Clock: {frequency:.6g} MHz (period {period} ns; "
              f"setup slack {slacks['setup']:g} ns, hold slack {slacks['hold']:g} ns)", flush=True)
        area = read_area(checkpoint, module, run_dir, args.innovus_bin)
        print(f"Post-route area: {area:.6g} um^2", flush=True)
        plan = subprocess.check_output(make + ["-s", "fom-benchmarks"], cwd=ROOT, text=True).split()
        benchmark_sizes = dict(entry.split(":", 1) for entry in plan)
        if len(plan) != 12 or len(benchmark_sizes) != 12:
            raise ValueError("Expected 12 distinct benchmarks from the Makefile")

        print("Running full riscv_top RTL cycle tests, then post-route benchmark power tests.", flush=True)
        subprocess.run(make + ["fom-cycles", "power-par", "test=all"], cwd=ROOT, check=True)
        cycles, power, view = read_benchmarks(run_dir, benchmark_sizes, args.power_view)
        gm_cycles = geometric_mean(cycles.values())
        gm_power = geometric_mean(power.values())
        fom = FOM_SCALE * frequency / (gm_cycles * (area * gm_power) ** (1 / 3))

        print(f"\n{'Benchmark':<12} {'Full cycles':>12} {'Power mode':>10} {'Power (mW)':>12}")
        for benchmark, size in benchmark_sizes.items():
            print(f"{benchmark:<12} {cycles[benchmark]:>12d} {size:>10} {power[benchmark]:>12.6g}")
        print(f"\nGM full cycles: {gm_cycles:.6g}")
        print(f"GM benchmark power: {gm_power:.6g} mW ({view})")
        print(f"FOM: {fom:.9g}")
        write_submission(args.submission_path, fom, frequency, gm_cycles, area, gm_power, view)
        print(f"Submission: {args.submission_path / 'results.zip'}")
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        print(f"FOM failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
