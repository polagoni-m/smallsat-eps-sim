"""Run ngspice in batch mode and parse wrdata output."""

from __future__ import annotations

import os
import shutil
import subprocess
import tempfile
from pathlib import Path

import numpy as np


def find_ngspice() -> str:
    env = os.environ.get("NGSPICE")
    if env:
        return env
    for name in ("ngspice_con", "ngspice"):
        exe = shutil.which(name)
        if exe:
            return exe
    raise FileNotFoundError("ngspice not found: set NGSPICE or put ngspice on PATH")


def version(exe: str | None = None) -> str:
    exe = exe or find_ngspice()
    out = subprocess.run([exe, "-v"], capture_output=True, text=True, check=False, timeout=60)
    for line in (out.stdout + out.stderr).splitlines():
        if "ngspice-" in line:
            return line.strip(" *")
    return "unknown"


def parse_wrdata(text: str) -> tuple[list[str], np.ndarray]:
    """Parse wrdata output written with wr_singlescale and wr_vecnames."""
    lines = [ln for ln in text.splitlines() if ln.strip()]
    if not lines:
        raise ValueError("empty wrdata output")
    header = lines[0].split()
    rows = [[float(x) for x in ln.split()] for ln in lines[1:]]
    data = np.asarray(rows, dtype=float)
    if data.ndim != 2 or data.shape[1] != len(header):
        raise ValueError(f"wrdata shape {data.shape} does not match header {header}")
    return header, data


def run(netlist: str, exe: str | None = None, keep: Path | None = None) -> tuple[list[str], np.ndarray]:
    """Run one netlist (which must write 'out.txt' via wrdata) and return its data."""
    exe = exe or find_ngspice()
    with tempfile.TemporaryDirectory() as td:
        cir = Path(td) / "run.cir"
        cir.write_text(netlist)
        proc = subprocess.run(
            [exe, "-b", "run.cir"], cwd=td, capture_output=True, text=True, check=False, timeout=300
        )
        out = Path(td) / "out.txt"
        if not out.exists():
            raise RuntimeError(f"ngspice produced no output:\n{proc.stdout}\n{proc.stderr}")
        text = out.read_text()
    if keep is not None:
        keep.write_text(netlist)
    return parse_wrdata(text)
