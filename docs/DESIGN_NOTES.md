# Design notes

These notes summarise the pipeline, the formulas the code implements, the main design choices and where each
headline number comes from. The full result tables, references and the shorter "Design notes" list are in the
[README](../README.md).

## What it does

The repository models the electrical power system of a small satellite in a 500 km circular low Earth orbit: a
2 x 10 triple-junction solar array (single-diode model fitted to the AZUR SPACE 3G30-Advanced datasheet), an
averaged buck converter with three MPPT algorithms, a 4S3P Li-ion pack (2RC model from Chen and Rincón-Mora) with
CC-CV charging, a 15-orbit power budget with depth of discharge, and a 5 V point-of-load regulator loop. MATLAB,
Simulink and Simscape Electrical (R2026b) do the modelling; ngspice re-solves the cell, the shaded string and the
POL filter as an independent cross-check. Everything is simulated. Parameters come from datasheets and published
papers; the load list, thermal constants and converter efficiencies are stated assumptions, and no physical
unit was measured.

## How it works

```mermaid
flowchart LR
    DS[cell_datasheet.m<br/>AZUR 3G30 BOL / EOL] --> FIT[fit_single_diode.m]
    FIT --> CELL[pv_cell_at.m<br/>pv_cell_current.m]
    CELL --> STR[pv_string_iv.m<br/>bypass_diode.m]
    CELL --> SSC[build_pv_iv_model.m<br/>Solar Cell block + pv_array.ssc]
    ORB[orbit_params.m<br/>shadow_function.m] --> ENV[orbit_environment.m<br/>array_thermal.m]
    ENV --> MPPT[build_mppt_model.m<br/>mppt_step.m]
    CELL --> MPPT
    MPPT -- eta_track --> BUD[run_power_budget.m<br/>battery_step.m, load_table.m]
    ENV --> BUD
    POL[pol_design.m<br/>build_pol_model.m] --> RES
    BUD --> RES[results/*.csv, *.png]
    STR --> RES
    SSC --> RES
    RES -- matlab_export/*.csv --> SP[spice/epsspice/compare.py<br/>netlists.py, ngspice.py]
    SP --> SPR[results/spice/*.csv<br/>results/spice_vs_matlab.csv]
```

Stages (all driven by [`matlab/scripts/run_all.m`](../matlab/scripts/run_all.m), one function per stage):

1. **`stage_pv`.** [`fit_single_diode.m`](../matlab/+epsim/fit_single_diode.m) fits I_ph, I_0, n and R_s to the
   datasheet points (R_sh fixed at 1000 ohm) and solves the effective E_G from dV_oc/dT.
   [`pv_cell_at.m`](../matlab/+epsim/pv_cell_at.m) translates the parameters to any (G, T) and
   [`pv_cell_current.m`](../matlab/+epsim/pv_cell_current.m) solves I(V) by Newton's method.
   [`pv_string_iv.m`](../matlab/+epsim/pv_string_iv.m) builds a 10-cell string with one bypass diode per cell.
   [`build_pv_iv_model.m`](../matlab/+epsim/build_pv_iv_model.m) runs the same cell through the Simscape Solar Cell
   block and the custom [`pv_array.ssc`](../matlab/+epslib/pv_array.ssc) component.
2. **`stage_orbit`.** [`orbit_params.m`](../matlab/+epsim/orbit_params.m) gives the Kepler period and cylindrical
   eclipse fraction; [`shadow_function.m`](../matlab/+epsim/shadow_function.m) gives the conical shadow with
   penumbra; [`array_thermal.m`](../matlab/+epsim/array_thermal.m) integrates a one-node panel temperature.
3. **`stage_mppt`.** [`build_mppt_model.m`](../matlab/+epsim/build_mppt_model.m) generates a Simscape averaged buck
   (battery held at 15.0 V) with a 10 Hz MATLAB Function controller calling
   [`mppt_step.m`](../matlab/+epsim/mppt_step.m). One orbit per algorithm; the tracking efficiency is written to
   `results/mppt_tracking.csv`.
4. **`stage_budget`.** Reads the P&O tracking efficiency back in and runs
   [`run_power_budget.m`](../matlab/+epsim/run_power_budget.m) for 15 orbits at BOL and EOL, stepping the pack with
   [`battery_step.m`](../matlab/+epsim/battery_step.m) against the load schedule in
   [`load_table.m`](../matlab/+epsim/load_table.m).
5. **`stage_pol`.** [`pol_design.m`](../matlab/+epsim/pol_design.m) tunes a PIDF with `pidtune`;
   [`build_pol_model.m`](../matlab/+epsim/build_pol_model.m) runs the 1 A to 3 A load step in Simscape.
6. **ngspice cross-check.** [`spice/epsspice/compare.py`](../spice/epsspice/compare.py) writes netlists with
   [`netlists.py`](../spice/epsspice/netlists.py), runs ngspice through
   [`ngspice.py`](../spice/epsspice/ngspice.py) and compares against the MATLAB exports in
   [`results/matlab_export/`](../results/matlab_export/).

## Key equations

**Single-diode cell** ([`pv_cell_current.m`](../matlab/+epsim/pv_cell_current.m)), solved for $I$ by Newton's
method, vectorised over $V$:

$$I = I_{ph} - I_0\left(e^{(V + I R_s)/a} - 1\right) - \frac{V + I R_s}{R_{sh}}, \qquad a = n V_t,\ V_t = \frac{kT}{q}$$

$I_{ph}$ photocurrent, $I_0$ diode saturation current, $n$ ideality factor, $R_s$ and $R_{sh}$ series and shunt
resistance.

**Translation to irradiance and temperature** ([`pv_cell_at.m`](../matlab/+epsim/pv_cell_at.m)), the SPICE diode
temperature law also used by the Simscape Solar Cell block and ngspice:

$$I_{ph} = I_{ph,ref}\frac{G}{G_{ref}}\big(1 + \alpha_{T}(T - T_{ref})\big), \qquad
I_0 = I_{0,ref}\left(\frac{T}{T_{ref}}\right)^{XTI/n}\exp\!\left[\left(\frac{T}{T_{ref}} - 1\right)\frac{E_G}{n V_t}\right]$$

$\alpha_T$ is `TIPH1` (the I_sc temperature coefficient), $E_G$ the effective band-gap voltage, $XTI$ the
saturation-current temperature exponent (3).

**Orbit period and eclipse fraction** ([`orbit_params.m`](../matlab/+epsim/orbit_params.m)):

$$T = 2\pi\sqrt{\frac{r^3}{\mu}}, \quad r = R_E + h, \qquad
f_E = \frac{1}{\pi}\arccos\!\left(\frac{\sqrt{h^2 + 2R_E h}}{r\cos\beta}\right)\ \text{for}\ |\beta| < \arcsin(R_E/r)$$

$\mu$ Earth's gravitational parameter, $h$ altitude, $\beta$ solar beta angle. Above $\beta^* = \arcsin(R_E/r)$ there
is no eclipse.

**Panel temperature** ([`array_thermal.m`](../matlab/+epsim/array_thermal.m)), forward Euler on the time grid:

$$C_a\frac{dT}{dt} = \alpha G - \frac{P_{elec}}{A} + \varepsilon_b F_{back}\, q_{IR} - (\varepsilon_f + \varepsilon_b)\sigma T^4$$

$C_a$ areal heat capacity, $\alpha$ absorptivity, $\varepsilon_f, \varepsilon_b$ front and back emissivity,
$F_{back}$ Earth-IR view factor, $q_{IR}$ Earth IR flux.

**Incremental-conductance MPP condition** ([`mppt_step.m`](../matlab/+epsim/mppt_step.m)): at the maximum power
point $dP/dV = 0$, i.e.

$$\frac{dI}{dV} + \frac{I}{V} = 0$$

The controller moves the duty cycle by a fixed step `dD` when the left side is outside a dead band `eps_g`
(raising the PV voltage means lowering $D$, since $V_{pv} = V_{bat}/D$ on the buck).

**Battery step** ([`battery_step.m`](../matlab/+epsim/battery_step.m)). Per cell the terminal voltage is
$v = \mathrm{OCV}(s) - v_1 - v_2 - iR_0$. For a requested pack power $P$, with $X = N_s(\mathrm{OCV} - v_1 - v_2)$ and
pack resistance $R_0 N_s/N_p$, the pack current is the smaller root of $R_0 I^2 - XI + P = 0$:

$$I = \frac{X - \sqrt{X^2 - 4R_0P}}{2R_0}, \qquad v_k \leftarrow e^{-\Delta t/R_kC_k}v_k + \left(1 - e^{-\Delta t/R_kC_k}\right)R_k i, \qquad s \leftarrow s - \frac{I\Delta t}{3600\,Q}$$

A negative discriminant is flagged as brownout. During charge the current is clipped to the CC limit and to the
current that puts the terminal voltage at the CV setpoint.

**Power margin** ([`run_all.m`](../matlab/scripts/run_all.m), `stage_budget`), per orbit in steady state:

$$\text{margin} = \frac{E_{avail} - E_{load} - E_{loss}}{E_{load} + E_{loss}}, \qquad
P_{avail} = N_s N_p\, P_{mp,cell}\, \eta_{track}\, \eta_{mppt}$$

with $P_{load,bus} = P_{load}/\eta_{pol}$ ([`run_power_budget.m`](../matlab/+epsim/run_power_budget.m)).

## Design choices

- **One temperature law in all three tools rather than a fitted correction per tool**, because the MATLAB model,
  the Simscape Solar Cell block and the ngspice diode then share the same equations, so their agreement (tens of
  microamps or better over 8 cases) is an implementation check rather than a fit-quality argument.
- **Averaged buck over a switching model**, because one orbit is 5677 s and a switching model would need sub-µs
  steps; the averaged model keeps the LC dynamics and the MPPT loop, and converter loss enters as a fixed 95 %
  factor.
- **MPPT efficiency measured once and reused as a constant in the budget**, instead of co-simulating the MPPT loop
  for 15 orbits; `stage_budget` reads the P&O value from `mppt_tracking.csv`.
- **IncCond with an idle re-probe in addition to the textbook form**, because the textbook dead bands stopped the
  tracker while the array warmed and the MPP drifted slowly (90.91 % vs 99.88 % over the orbit).
- **Battery-dominated bus with a POL regulator on every load**, so the bus voltage is the pack voltage
  (12.0-16.4 V) and the budget only has to check that window and the CC-CV limits.
- **Exact zero-order-hold update for the RC states and coulomb counting for SOC**, so the step size does not
  change the RC response and the charge bookkeeping is exact.
- **PIDF rather than PI for the POL loop**, because the LC resonance is near 5 kHz and the 10 kHz crossover target
  needs phase lead (comment in [`pol_design.m`](../matlab/+epsim/pol_design.m)).
- **ngspice at `RELTOL=1e-7`**, because the default 1e-3 left the DC solution near the MPP off by about 1 mA.

## Limits and assumptions

- Simulation only. Datasheet and paper parameters, no measurements on any physical cell, converter or pack.
- Converters are averaged: no switching ripple, EMI, device losses or start-up; efficiencies are fixed (95 % MPPT,
  90 % POL).
- EOL is the datasheet's 1E15 e-/cm² column applied as a scenario; there is no radiation-degradation model.
- One-node thermal model with assumed emissivity (0.85), heat capacity (2500 J/m²K) and view factor (0.3); no
  albedo, no conduction. The temperature coefficients are extrapolated below their 28-140 °C datasheet range.
- R_sh = 1000 ohm and the bypass-diode parameters are assumptions.
- One battery cell type, room temperature, no ageing, perfectly balanced cells, same parameters for charge and
  discharge.
- Sun-pointing array, β fixed at 0° (worst case), fixed Sun direction.
- The MPPT runs hold the battery at 15.0 V; three algorithms, one orbit each.
- No global MPPT: the shaded P-V curves have 2 local maxima and a hill climber can stop on the lower one.
- The load list is an illustrative design input, not a specific mission.

## Where the numbers come from

All MATLAB numbers are produced by [`matlab/scripts/run_all.m`](../matlab/scripts/run_all.m) (stage named in the
second column); ngspice numbers by [`spice/epsspice/compare.py`](../spice/epsspice/compare.py).

| Headline result | Producer | Output file |
|---|---|---|
| Fitted BOL parameters (I_ph 1.2001 A, n 2.10, R_s 0.0808 ohm) | `stage_pv` | [`results/pv_fit_params.csv`](../results/pv_fit_params.csv) |
| P_mp 2.808 W BOL / 2.495 W EOL; dV_mp/dT and dI_mp/dT checks | `stage_pv` | [`results/pv_datasheet_vs_model.csv`](../results/pv_datasheet_vs_model.csv) |
| Simscape block and custom component vs MATLAB I-V | `stage_pv` | [`results/pv_simscape_vs_analytic.csv`](../results/pv_simscape_vs_analytic.csv) |
| ngspice vs MATLAB (cell, string, POL filter) | `compare.py` | [`results/spice_vs_matlab.csv`](../results/spice_vs_matlab.csv) |
| Shaded string P_max 28.08 / 24.44 / 17.20 W, local maxima | `stage_pv` | [`results/string_shading_mpp_matlab.csv`](../results/string_shading_mpp_matlab.csv) |
| Period 94.62 min, eclipse 35.75 min, panel −97.5 °C to +39.9 °C | `stage_orbit` | [`results/orbit_geometry.csv`](../results/orbit_geometry.csv) |
| Eclipse duration vs β | `stage_orbit` | [`results/eclipse_vs_beta.csv`](../results/eclipse_vs_beta.csv) |
| Tracking efficiency 99.82 % / 90.91 % / 99.88 % | `stage_mppt` | [`results/mppt_tracking.csv`](../results/mppt_tracking.csv) |
| Power margin +80.5 % BOL / +58.8 % EOL, DoD 27.5 % / 28.0 % | `stage_budget` | [`results/margin_table.csv`](../results/margin_table.csv) |
| Load list, 16.25 W orbit average at loads | `stage_budget` | [`results/load_budget.csv`](../results/load_budget.csv) |
| Energy closure | `stage_budget` | [`results/energy_balance_BOL.csv`](../results/energy_balance_BOL.csv) |
| POL crossover and phase margin | `stage_pol` | [`results/pol_design.csv`](../results/pol_design.csv) |
| POL undershoot 264 / 222 mV, recovery 131 / 118 µs | `stage_pol` | [`results/pol_regulation.csv`](../results/pol_regulation.csv) |
| MATLAB tests 43 / 43 passed | [`run_tests.m`](../matlab/scripts/run_tests.m) | [`results/matlab_test_results.txt`](../results/matlab_test_results.txt) |

The MATLAB stages cannot run in CI (no MATLAB on GitHub runners), so their outputs are committed and the
pytest suite in [`spice/tests/`](../spice/tests/) checks that they parse and are self-consistent, while CI re-runs
every ngspice analysis against the committed exports.
