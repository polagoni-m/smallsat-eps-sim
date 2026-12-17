"""Checks that the committed MATLAB/ngspice results exist, parse and are self-consistent."""

import csv
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
RES = ROOT / "results"

REQUIRED = [
    "pv_fit_params.csv",
    "pv_datasheet_vs_model.csv",
    "pv_simscape_vs_analytic.csv",
    "string_shading_mpp_matlab.csv",
    "orbit_geometry.csv",
    "eclipse_vs_beta.csv",
    "mppt_tracking.csv",
    "power_budget_per_orbit_BOL.csv",
    "power_budget_per_orbit_EOL.csv",
    "margin_table.csv",
    "load_budget.csv",
    "energy_balance_BOL.csv",
    "pol_design.csv",
    "pol_regulation.csv",
    "spice_vs_matlab.csv",
    "matlab_test_results.txt",
]


def rows(name):
    with open(RES / name, newline="") as fh:
        return list(csv.DictReader(fh))


@pytest.mark.parametrize("name", REQUIRED)
def test_result_file_exists(name):
    path = RES / name
    assert path.is_file(), f"missing {name}"
    assert path.stat().st_size > 0


@pytest.mark.parametrize("name", [n for n in REQUIRED if n.endswith(".csv")])
def test_csv_parses_with_numbers(name):
    r = rows(name)
    assert len(r) >= 1
    numeric = 0
    for v in r[0].values():
        try:
            float(v)
            numeric += 1
        except (TypeError, ValueError):
            pass
    assert numeric >= 1


def test_datasheet_points_reproduced():
    for r in rows("pv_datasheet_vs_model.csv"):
        if r["quantity"] in ("Isc", "Voc", "Vmp", "Imp", "Pmp", "dVoc/dT", "dIsc/dT"):
            assert abs(float(r["error_pct"])) < 0.1, r


def test_orbit_period_and_eclipse():
    r = rows("orbit_geometry.csv")[0]
    assert 94.0 < float(r["period_min"]) < 95.5
    assert abs(float(r["eclipse_frac_cylindrical"]) - float(r["eclipse_frac_conical_nu_lt_0p5"])) < 1e-3


def test_margin_table_sane():
    for r in rows("margin_table.csv"):
        assert 0 < float(r["DoD_max_pct"]) < 100
        assert float(r["power_margin_pct"]) > 0
        assert r["brownout"].lower() in ("false", "0")


def test_energy_balance_closes():
    r = rows("energy_balance_BOL.csv")[0]
    assert abs(float(r["closure_Wh"])) < 1e-6
    assert abs(float(r["storage_closure_Wh"])) < 0.01 * abs(float(r["E_chem_Wh"])) + 0.05


def test_spice_comparisons_pass():
    checked = [r for r in rows("spice_vs_matlab.csv") if r["pass"] != ""]
    assert len(checked) >= 10
    assert all(r["pass"] == "True" for r in checked)


def test_matlab_tests_recorded_as_passing():
    text = (RES / "matlab_test_results.txt").read_text()
    assert "Failed: 0" in text
