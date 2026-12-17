import re

import pytest

from spice.epsspice import netlists
from spice.epsspice.compare import RES


@pytest.fixture(scope="module")
def cell():
    return netlists.read_cell_params(RES / "pv_fit_params.csv", "BOL")


def test_params_are_physical(cell):
    assert 1.0 < cell.iph < 1.3
    assert 0 < cell.i0 < 1e-15
    assert 1.0 < cell.n < 6.0
    assert 0 < cell.rs < 1.0
    assert cell.g_ref == pytest.approx(1367)


def test_iph_scales_with_irradiance_and_temperature(cell):
    assert cell.iph_at(cell.g_ref, 28.0) == pytest.approx(cell.iph, rel=1e-12)
    assert cell.iph_at(cell.g_ref / 2, 28.0) == pytest.approx(cell.iph / 2, rel=1e-12)
    # +50 K with TIPH1 = dIsc/dT / Isc  ->  +50 * 0.85 mA (datasheet)
    assert cell.iph_at(cell.g_ref, 78.0) - cell.iph == pytest.approx(50 * 0.85e-3 * cell.iph / 1.2, rel=1e-3)


def test_cell_netlist_structure(cell):
    nl = netlists.cell_iv_netlist(cell, 1367, 80)
    assert "TEMP=80" in nl and "TNOM=28" in nl
    assert re.search(r"^D1 j 0 dcell$", nl, re.M)
    assert ".dc Vs -0.3 3.6 0.01" in nl
    assert nl.rstrip().endswith(".end")


def test_string_netlist_has_one_bypass_per_cell(cell):
    nl = netlists.string_netlist(cell, [1367.0] * 9 + [273.4], (1e-12, 1.0))
    assert len(re.findall(r"^X\d+ ", nl, re.M)) == 10
    # bypass diode: anode on the cell's negative node, cathode on the positive node
    assert "Dby n p dbyp" in nl
    assert "Vs n10 0 DC 0" in nl


def test_bypass_params_from_csv():
    is_bp, n_bp = netlists.read_bypass(RES / "bypass_diode_params.csv")
    assert is_bp == pytest.approx(1e-12)
    assert n_bp == pytest.approx(1.0)


def test_lc_filter_netlist():
    nl = netlists.lc_filter_netlist(16.4, 10e-6, 0.02, 100e-6, 0.01, 5.0)
    assert "AC 16.4" in nl and ".ac dec 20 10 1e6" in nl
