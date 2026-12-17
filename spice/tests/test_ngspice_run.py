"""Runs ngspice if it is installed (CI installs it with apt); skipped otherwise."""

import numpy as np
import pytest

from spice.epsspice import netlists, ngspice
from spice.epsspice.compare import RES

try:
    EXE = ngspice.find_ngspice()
except FileNotFoundError:  # pragma: no cover - depends on the machine
    EXE = None

pytestmark = pytest.mark.skipif(EXE is None, reason="ngspice not installed")


def test_cell_at_reference_matches_datasheet():
    p = netlists.read_cell_params(RES / "pv_fit_params.csv", "BOL")
    _, d = ngspice.run(netlists.cell_iv_netlist(p, 1367, 28), EXE)
    v, i = d[:, 1], d[:, 2]
    isc = np.interp(0.0, v, i)
    voc = np.interp(0.0, -i, v)  # i decreases with v
    pmp = np.max(v * i)
    # AZUR SPACE 3G30-Advanced (6x12) CIC, BOL: Isc 1.200 A, Voc 2.700 V, Pmp 2.4 V x 1.170 A
    assert isc == pytest.approx(1.200, abs=2e-3)
    assert voc == pytest.approx(2.700, abs=5e-3)
    assert pmp == pytest.approx(2.808, rel=5e-3)


def test_version_string():
    assert "ngspice" in ngspice.version(EXE)
