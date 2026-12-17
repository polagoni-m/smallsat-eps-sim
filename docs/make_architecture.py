"""Draw docs/architecture.png (block diagram of the simulated EPS and the tool flow)."""

from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.patches import FancyArrowPatch, FancyBboxPatch  # noqa: E402

fig, ax = plt.subplots(figsize=(13, 6.2))
ax.set_xlim(0, 13)
ax.set_ylim(0, 6.2)
ax.axis("off")


def box(x, y, w, h, text, fc):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.05", fc=fc, ec="#333", lw=1.2))
    ax.text(x + w / 2, y + h / 2, text, ha="center", va="center", fontsize=8.6)


def arrow(x1, y1, x2, y2, label=""):
    ax.add_patch(FancyArrowPatch((x1, y1), (x2, y2), arrowstyle="-|>", mutation_scale=12, lw=1.3, color="#333"))
    if label:
        ax.text((x1 + x2) / 2, (y1 + y2) / 2 + 0.12, label, ha="center", fontsize=7.5, color="#444")


env, pwr, ctl, chk = "#dbeafe", "#fde68a", "#d1fae5", "#fbcfe8"
ax.text(0.1, 5.95, "Simulated EPS (power path)", fontsize=11, weight="bold")
box(0.2, 4.3, 2.1, 1.3, "Orbit + environment\n500 km, beta = 0\nshadow function\n(umbra/penumbra)", env)
box(0.2, 2.6, 2.1, 1.3, "Panel thermal node\nalpha = 0.91 (datasheet)\nT(t) over the orbit", env)
box(
    3.0, 3.4, 2.3, 1.6, "Solar array\n2 strings x 10 cells\n3G30-Advanced CIC\nsingle-diode model\n+ bypass diodes", pwr
)
box(6.0, 3.4, 2.1, 1.6, "MPPT buck\n(average model)\nP&O / IncCond\n10 Hz duty update", pwr)
box(8.8, 3.4, 1.9, 1.6, "Battery-dominated\nbus 12.0-16.4 V\n4S3P Li-ion\n2RC, CC-CV", pwr)
box(11.3, 4.4, 1.5, 1.0, "5 V POL buck\nPIDF loop", pwr)
box(11.3, 2.9, 1.5, 1.2, "Loads\n9 entries\nduty cycles", pwr)
arrow(2.3, 4.95, 3.0, 4.5, "G(t)")
arrow(2.3, 3.25, 3.0, 3.8, "T(t)")
arrow(5.3, 4.2, 6.0, 4.2, "Vpv, Ipv")
arrow(8.1, 4.2, 8.8, 4.2, "P_in")
arrow(10.7, 4.5, 11.3, 4.9)
arrow(10.7, 3.8, 11.3, 3.5)

ax.text(0.1, 1.95, "Tools and cross-checks", fontsize=11, weight="bold")
box(0.2, 0.2, 2.8, 1.45, "MATLAB (analytic)\nfit to datasheet, string solver,\norbit/battery/budget scripts", ctl)
box(
    3.3,
    0.2,
    3.0,
    1.45,
    "Simulink / Simscape Electrical\nSolar Cell block, custom .ssc array,\nMPPT + POL average models",
    ctl,
)
box(6.6, 0.2, 2.6, 1.45, "ngspice (batch)\ncell I-V, shaded string,\nPOL filter .ac", chk)
box(9.5, 0.2, 3.3, 1.45, "Tests\nmatlab.unittest (local R2026b)\npytest + ngspice (GitHub CI)", chk)
arrow(3.0, 0.92, 3.3, 0.92)
arrow(6.3, 0.92, 6.6, 0.92)
arrow(9.2, 0.92, 9.5, 0.92)
fig.tight_layout()
out = Path(__file__).with_name("architecture.png")
fig.savefig(out, dpi=130)
print(out.name)
