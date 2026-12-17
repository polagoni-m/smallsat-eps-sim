"""Run every ngspice analysis and compare it with the MATLAB exports.

Usage (from the repository root):
    python -m spice.epsspice.compare                 # writes results/spice/ and results/spice_vs_matlab.csv
    python -m spice.epsspice.compare --out /tmp/x    # write somewhere else (CI)
"""

from __future__ import annotations

import argparse
import csv
from collections import defaultdict
from pathlib import Path

import numpy as np

from . import netlists, ngspice

ROOT = Path(__file__).resolve().parents[2]
RES = ROOT / "results"
EXP = RES / "matlab_export"

# acceptance limits for the comparison (absolute)
TOL_CELL_A = 1e-4  # cell current, A
TOL_STRING_A = 2e-3  # string current, A (bisection + interpolation of the MATLAB curve)
TOL_MAG_DB = 0.05
TOL_PHASE_DEG = 0.5


def read_csv(path: Path) -> list[dict[str, str]]:
    with open(path, newline="") as fh:
        return list(csv.DictReader(fh))


def write_csv(path: Path, header: list[str], rows: list[list]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(header)
        w.writerows(rows)


def cell_cases() -> dict[int, dict]:
    cases: dict[int, dict] = defaultdict(lambda: {"V": [], "I": []})
    for r in read_csv(EXP / "cell_iv_analytic.csv"):
        c = cases[int(r["case"])]
        c["G"], c["T"] = float(r["G_Wm2"]), float(r["T_C"])
        c["V"].append(float(r["V"]))
        c["I"].append(float(r["I"]))
    return dict(cases)


def run_cells(p, exe, out: Path, nl_dir: Path | None):
    summary, rows, curves = [], [], {}
    for k, c in sorted(cell_cases().items()):
        keep = nl_dir / f"cell_iv_case{k}.cir" if nl_dir else None
        _, d = ngspice.run(netlists.cell_iv_netlist(p, c["G"], c["T"]), exe, keep)
        v_sp, i_sp = d[:, 1], d[:, 2]
        v_m, i_m = np.asarray(c["V"]), np.asarray(c["I"])
        i_m_at = np.interp(v_sp, v_m, i_m)
        mask = (v_sp >= 0) & (i_m_at >= -0.05)
        err = np.abs(i_sp - i_m_at)[mask]
        pmp_sp, pmp_m = np.max(v_sp[mask] * i_sp[mask]), np.max(v_m * i_m)
        summary.append(
            [
                "cell_iv",
                f"G={c['G']:g} T={c['T']:g}C",
                "max_abs_dI_A",
                err.max(),
                TOL_CELL_A,
                bool(err.max() <= TOL_CELL_A),
            ]
        )
        summary.append(
            ["cell_iv", f"G={c['G']:g} T={c['T']:g}C", "Pmp_rel_diff_pct", 100 * (pmp_sp - pmp_m) / pmp_m, "", ""]
        )
        rows += [[k, c["G"], c["T"], a, b] for a, b in zip(v_sp, i_sp, strict=True)]
        curves[k] = (c, v_sp, i_sp)
    write_csv(out / "cell_iv_ngspice.csv", ["case", "G_Wm2", "T_C", "V", "I"], rows)
    return summary, curves


def run_strings(p, exe, out: Path, nl_dir: Path | None):
    g_by_case: dict[str, list[float]] = defaultdict(list)
    for r in read_csv(EXP / "shading_cases.csv"):
        g_by_case[r["case"]].append(float(r["G_Wm2"]))
    mat: dict[str, tuple[list, list]] = defaultdict(lambda: ([], []))
    for r in read_csv(EXP / "string_shading_matlab.csv"):
        mat[r["case"]][0].append(float(r["V"]))
        mat[r["case"]][1].append(float(r["I"]))
    bypass = netlists.read_bypass(RES / "bypass_diode_params.csv")
    summary, rows, curves = [], [], {}
    for name, g in g_by_case.items():
        keep = nl_dir / f"string_{name}.cir" if nl_dir else None
        _, d = ngspice.run(netlists.string_netlist(p, g, bypass), exe, keep)
        v_sp, i_sp = d[:, 1], d[:, 2]
        vm, im = np.asarray(mat[name][0]), np.asarray(mat[name][1])
        order = np.argsort(vm)
        i_m_at = np.interp(v_sp, vm[order], im[order])
        mask = (v_sp >= -5) & (v_sp <= vm.max()) & (i_sp > 0)
        err = np.abs(i_sp - i_m_at)[mask]
        pm = v_sp * i_sp
        pmax_sp = pm[v_sp > 0].max()
        pmax_m = np.max(vm * im)
        summary.append(
            ["string_shading", name, "max_abs_dI_A", err.max(), TOL_STRING_A, bool(err.max() <= TOL_STRING_A)]
        )
        summary.append(["string_shading", name, "Pmax_ngspice_W", pmax_sp, "", ""])
        summary.append(["string_shading", name, "Pmax_rel_diff_pct", 100 * (pmax_sp - pmax_m) / pmax_m, "", ""])
        rows += [[name, a, b] for a, b in zip(v_sp, i_sp, strict=True)]
        curves[name] = (vm, im, v_sp, i_sp)
    write_csv(out / "string_shading_ngspice.csv", ["case", "V", "I"], rows)
    return summary, curves


def run_filter(exe, out: Path, nl_dir: Path | None):
    prm = read_csv(EXP / "pol_filter_params.csv")[0]
    nl = netlists.lc_filter_netlist(
        float(prm["Vin_V"]),
        float(prm["L_H"]),
        float(prm["RL_ohm"]),
        float(prm["C_F"]),
        float(prm["Resr_ohm"]),
        float(prm["Rload_ohm"]),
    )
    keep = nl_dir / "pol_lc_filter_ac.cir" if nl_dir else None
    _, d = ngspice.run(nl, exe, keep)
    f, mag, ph = d[:, 0], d[:, 1], np.degrees(d[:, 2])
    m = read_csv(EXP / "pol_gvd_bode_matlab.csv")
    fm = np.array([float(r["f_Hz"]) for r in m])
    magm = np.array([float(r["mag_dB"]) for r in m])
    phm = np.array([float(r["phase_deg"]) for r in m])
    magm_at = np.interp(np.log10(f), np.log10(fm), magm)
    phm_at = np.interp(np.log10(f), np.log10(fm), phm)
    dph = (ph - phm_at + 180.0) % 360.0 - 180.0
    peak_f_sp, peak_f_m = f[np.argmax(mag)], fm[np.argmax(magm)]
    summary = [
        [
            "pol_filter_ac",
            "Gvd",
            "max_abs_dMag_dB",
            np.abs(mag - magm_at).max(),
            TOL_MAG_DB,
            bool(np.abs(mag - magm_at).max() <= TOL_MAG_DB),
        ],
        [
            "pol_filter_ac",
            "Gvd",
            "max_abs_dPhase_deg",
            np.abs(dph).max(),
            TOL_PHASE_DEG,
            bool(np.abs(dph).max() <= TOL_PHASE_DEG),
        ],
        ["pol_filter_ac", "Gvd", "peak_mag_dB_ngspice", mag.max(), "", ""],
        ["pol_filter_ac", "Gvd", "peak_freq_Hz_ngspice", peak_f_sp, "", ""],
        ["pol_filter_ac", "Gvd", "peak_freq_Hz_matlab", peak_f_m, "", ""],
    ]
    write_csv(
        out / "pol_gvd_ngspice.csv",
        ["f_Hz", "mag_dB", "phase_deg"],
        [[a, b, c] for a, b, c in zip(f, mag, ph, strict=True)],
    )
    return summary, (f, mag, ph, fm, magm, phm)


def plot(cell_curves, string_curves, bode, path: Path) -> None:
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    fig, ax = plt.subplots(1, 3, figsize=(15, 4.2))
    for k in (1, 3, 5, 7):
        if k not in cell_curves:
            continue
        c, v, i = cell_curves[k]
        m = (np.asarray(c["V"]) >= 0) & (np.asarray(c["I"]) >= 0)
        ax[0].plot(
            np.asarray(c["V"])[m],
            np.asarray(c["I"])[m],
            lw=2.2,
            alpha=0.5,
            label=f"MATLAB {c['G']:g} W/m², {c['T']:g} °C",
        )
        ms = (v >= 0) & (i >= 0)
        ax[0].plot(v[ms][::12], i[ms][::12], "k.", ms=3)
    ax[0].set(xlabel="Cell voltage (V)", ylabel="Cell current (A)", title="Cell I-V: MATLAB (lines) vs ngspice (dots)")
    ax[0].legend(fontsize=7)
    for name, (vm, im, v, i) in string_curves.items():
        m = (vm > 0) & (im > 0)
        ax[1].plot(vm[m], vm[m] * im[m], lw=2.2, alpha=0.5, label=f"MATLAB {name}")
        ms = (v > 0) & (i > 0)
        ax[1].plot(v[ms][::15], v[ms][::15] * i[ms][::15], "k.", ms=3)
    ax[1].set(xlabel="String voltage (V)", ylabel="String power (W)", title="Partial shading P-V (dots: ngspice)")
    ax[1].legend(fontsize=7)
    f, mag, _, fm, magm, _ = bode
    ax[2].semilogx(fm, magm, lw=2.2, alpha=0.5, label="MATLAB bode(ss)")
    ax[2].semilogx(f, mag, "k.", ms=3, label="ngspice .ac")
    ax[2].set(xlabel="Frequency (Hz)", ylabel="|Gvd| (dB)", title="POL buck control-to-output, Vin = 16.4 V")
    ax[2].legend(fontsize=8)
    for a in ax:
        a.grid(alpha=0.3)
    fig.tight_layout()
    fig.savefig(path, dpi=120)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--out", type=Path, default=RES / "spice", help="output folder for ngspice CSVs")
    ap.add_argument("--summary", type=Path, default=RES / "spice_vs_matlab.csv")
    ap.add_argument(
        "--netlists",
        type=Path,
        default=ROOT / "spice" / "netlists",
        help="folder to save the generated netlists (use '' to skip)",
    )
    ap.add_argument("--figure", type=Path, default=RES / "fig_spice_vs_matlab.png")
    ap.add_argument("--no-figure", action="store_true")
    args = ap.parse_args(argv)
    exe = ngspice.find_ngspice()
    nl_dir = args.netlists if str(args.netlists) not in ("", ".") else None
    if nl_dir:
        nl_dir.mkdir(parents=True, exist_ok=True)
    args.out.mkdir(parents=True, exist_ok=True)
    p = netlists.read_cell_params(RES / "pv_fit_params.csv", "BOL")
    s1, cc = run_cells(p, exe, args.out, nl_dir)
    s2, sc = run_strings(p, exe, args.out, nl_dir)
    s3, bd = run_filter(exe, args.out, nl_dir)
    summary = s1 + s2 + s3
    write_csv(args.summary, ["analysis", "case", "metric", "value", "tolerance", "pass"], summary)
    (args.out / "ngspice_version.txt").write_text(ngspice.version(exe) + "\n")
    if not args.no_figure:
        plot(cc, sc, bd, args.figure)
    failed = [r for r in summary if r[5] != "" and not r[5]]
    for r in summary:
        print(*r, sep=", ")
    print(f"{len(failed)} comparison(s) outside tolerance")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
