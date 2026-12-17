"""Netlist generators. Parameters come from the CSV files written by MATLAB."""

from __future__ import annotations

import csv
from dataclasses import dataclass
from pathlib import Path

T_REF_C = 28.0  # datasheet measurement temperature (degC)
# tighter than the SPICE defaults (RELTOL=1e-3) so the comparison measures the
# model, not the Newton stopping tolerance
TOL_OPTS = "RELTOL=1e-7 ABSTOL=1e-12 VNTOL=1e-9"


@dataclass(frozen=True)
class CellParams:
    iph: float
    i0: float
    n: float
    rs: float
    rsh: float
    eg: float
    xti: float
    tiph1: float
    g_ref: float
    t_ref_k: float

    def iph_at(self, g: float, t_c: float) -> float:
        """Photocurrent at irradiance g (W/m^2) and temperature t_c (degC)."""
        return self.iph * (g / self.g_ref) * (1.0 + self.tiph1 * (t_c + 273.15 - self.t_ref_k))


def read_cell_params(path: Path, condition: str = "BOL") -> CellParams:
    with open(path, newline="") as fh:
        for row in csv.DictReader(fh):
            if row["condition"] == condition:
                return CellParams(
                    iph=float(row["Iph_A"]),
                    i0=float(row["I0_A"]),
                    n=float(row["n"]),
                    rs=float(row["Rs_ohm"]),
                    rsh=float(row["Rsh_ohm"]),
                    eg=float(row["EG_V"]),
                    xti=float(row["XTI"]),
                    tiph1=float(row["TIPH1_perK"]),
                    g_ref=float(row["Gref_Wm2"]),
                    t_ref_k=float(row["Tref_K"]),
                )
    raise KeyError(f"condition {condition!r} not found in {path}")


def read_bypass(path: Path) -> tuple[float, float]:
    with open(path, newline="") as fh:
        row = next(csv.DictReader(fh))
    return float(row["IS_A"]), float(row["N"])


def _control(outfile: str, vectors: str) -> str:
    return (
        ".control\n"
        "set wr_singlescale\n"
        "set wr_vecnames\n"
        "option numdgt=10\n"
        "run\n"
        f"wrdata {outfile} {vectors}\n"
        ".endc\n"
    )


def cell_model_line(p: CellParams) -> str:
    return f".model dcell D(IS={p.i0:.10e} N={p.n:.10g} EG={p.eg:.10g} XTI={p.xti:.10g})\n"


def cell_iv_netlist(p: CellParams, g: float, t_c: float, outfile: str = "out.txt") -> str:
    """Single cell swept from -0.3 V to 3.6 V (same grid as the MATLAB export)."""
    return (
        f"* single-diode triple-junction cell, G={g:g} W/m2, T={t_c:g} C\n"
        f".options TNOM={T_REF_C:g} TEMP={t_c:g} {TOL_OPTS}\n"
        + cell_model_line(p)
        + f"Iph 0 j DC {p.iph_at(g, t_c):.10e}\n"
        "D1 j 0 dcell\n"
        f"Rsh j 0 {p.rsh:.10g}\n"
        f"Rs j p {p.rs:.10g}\n"
        "Vs p 0 DC 0\n"
        ".dc Vs -0.3 3.6 0.01\n"
        + _control(outfile, "v(p) i(vs)")
        + ".end\n"
    )


def string_netlist(
    p: CellParams, g_cells: list[float], bypass: tuple[float, float], outfile: str = "out.txt"
) -> str:
    """Series string, one antiparallel bypass diode per cell, at the reference temperature."""
    is_bp, n_bp = bypass
    t_c = p.t_ref_k - 273.15
    lines = [
        f"* {len(g_cells)}-cell string with bypass diodes, T={t_c:g} C",
        f".options TNOM={t_c:g} TEMP={t_c:g} {TOL_OPTS}",
        cell_model_line(p).rstrip(),
        f".model dbyp D(IS={is_bp:.6e} N={n_bp:g})",
        ".subckt cell p n iph=1",
        "Iph n j DC {iph}",
        "D1 j n dcell",
        f"Rsh j n {p.rsh:.10g}",
        f"Rs j p {p.rs:.10g}",
        "Dby n p dbyp",
        ".ends cell",
    ]
    prev = "0"
    for k, g in enumerate(g_cells, start=1):
        node = f"n{k}"
        lines.append(f"X{k} {node} {prev} cell iph={p.iph_at(g, t_c):.10e}")
        prev = node
    lines.append(f"Vs {prev} 0 DC 0")
    lines.append(".dc Vs -8 30 0.02")
    return "\n".join(lines) + "\n" + _control(outfile, f"v({prev}) i(vs)") + ".end\n"


def lc_filter_netlist(
    vin: float, l_h: float, rl: float, c_f: float, resr: float, rload: float, outfile: str = "out.txt"
) -> str:
    """Average-model buck: small-signal duty -> output equals Vin times the LC filter response."""
    return (
        "* buck output filter, control-to-output response (AC source amplitude = Vin)\n"
        f"Vac a 0 DC 0 AC {vin:g}\n"
        f"RL a b {rl:g}\n"
        f"L1 b out {l_h:g}\n"
        f"Resr out c {resr:g}\n"
        f"C1 c 0 {c_f:g}\n"
        f"Rload out 0 {rload:g}\n"
        ".ac dec 20 10 1e6\n"
        + _control(outfile, "vdb(out) vp(out)")
        + ".end\n"
    )
