# smallsat-eps-sim

![Simulated solar-array MPPT over one LEO orbit](docs/media/demo.gif)

*Simulink/Simscape simulation of solar-array MPPT over one 500 km LEO orbit: available MPP power vs perturb-and-observe and incremental conductance, sped up (committed `results/mppt_trace_po.csv` and `results/mppt_trace_inccond.csv`)*

Simulation study of a small-satellite electrical power system (EPS): a triple-junction solar array fitted to a public datasheet, MPPT on an averaged buck converter, a Li-ion battery with CC-CV charging, a LEO orbit power budget with depth of discharge over 15 orbits, a 5 V point-of-load regulator loop, and ngspice cross-checks. Built in MATLAB/Simulink/Simscape Electrical (R2026b) with ngspice.

**Simulation only — no hardware.** Every number below comes from a run stored in [`results/`](results/). Model parameters come from datasheets and papers (cited below), not from measurements.

![architecture](docs/architecture.png)

## What is modelled

| Block | Model | Where |
|---|---|---|
| Solar cell | Single-diode model fitted to the AZUR SPACE 3G30-Advanced (6x12) CIC datasheet, BOL and EOL (1 MeV e⁻, 1E15 cm⁻²) columns. SPICE diode temperature law | `matlab/+epsim/fit_single_diode.m`, `pv_cell_at.m` |
| Solar array | 2 strings × 10 cells, one bypass diode per cell, partial-shading solver | `pv_string_iv.m` |
| Simscape cross-check | Simscape Electrical **Solar Cell** block, plus a custom Simscape-language array (`+epslib/pv_array.ssc`) with irradiance and temperature as physical-signal inputs | `build_pv_iv_model.m` |
| Orbit | 500 km circular, β = 0° (worst case), Kepler period, cylindrical eclipse fraction, conical shadow function with penumbra | `orbit_params.m`, `shadow_function.m` |
| Array temperature | One-node areal energy balance (absorptivity from the datasheet, other terms assumed) | `array_thermal.m` |
| MPPT | Averaged buck converter in Simscape, discrete MATLAB Function controller at 10 Hz: perturb-and-observe, incremental conductance, and incremental conductance with idle re-probe | `build_mppt_model.m`, `mppt_step.m` |
| Battery | 2RC equivalent circuit of Chen & Rincón-Mora (2006), 4S3P pack, coulomb counting, CC-CV (0.5C, 4.1 V/cell) | `battery_*.m` |
| Distribution + loads | Battery-dominated bus (12.0–16.4 V), POL regulators at 90 % efficiency, 9 loads with duty cycles | `load_table.m`, `run_power_budget.m` |
| Bus regulation | 5 V POL averaged buck with a PIDF voltage loop tuned with `pidtune`, load-step test in Simscape | `pol_*.m`, `build_pol_model.m` |
| SPICE | ngspice: cell I–V at 8 (G, T) points, shaded 10-cell string with bypass diodes, POL filter `.ac` response | `spice/epsspice/` |

## Results

### 1. Solar cell fit vs datasheet ([pv_datasheet_vs_model.csv](results/pv_datasheet_vs_model.csv), [pv_fit_params.csv](results/pv_fit_params.csv))

Fitted BOL parameters at 1367 W/m², 28 °C: I_ph = 1.2001 A, I₀ = 3.64e-22 A, n = 2.10, R_s = 0.0808 Ω, R_sh = 1000 Ω (fixed, not in the datasheet), effective E_G = 4.50 V (solved to match dV_oc/dT), XTI = 3.

The fit reproduces I_sc, V_oc, V_mp, I_mp and P_mp (2.808 W BOL, 2.495 W EOL) to better than 1e-6 %, and dV_oc/dT and dI_sc/dT by construction. Two temperature coefficients were **not** fitted and serve as a check:

| Quantity | Datasheet | Model | Error |
|---|---|---|---|
| dV_mp/dT, BOL | −6.7 mV/K | −6.55 mV/K | −2.2 % |
| dI_mp/dT, BOL | +0.57 mA/K | +0.64 mA/K | +11.7 % |
| dV_mp/dT, EOL | −7.2 mV/K | −7.01 mV/K | −2.6 % |
| dI_mp/dT, EOL | +0.66 mA/K | +0.65 mA/K | −2.2 % |

![I-V](results/fig_pv_iv_pv.png)

### 2. Three implementations of the same cell ([pv_simscape_vs_analytic.csv](results/pv_simscape_vs_analytic.csv), [spice_vs_matlab.csv](results/spice_vs_matlab.csv))

Eight cases: G = 1367/1000/500/250 W/m² at 28 °C and T = −40/0/80/120 °C at 1367 W/m².

| Comparison (first quadrant of the I–V curve) | Max \|ΔI\| over 8 cases | P_mp difference (max of the sampled sweep) |
|---|---|---|
| Simscape **Solar Cell** block (8-parameter mode, I_s2 = 0) vs MATLAB | 28.9 µA | < 0.001 % |
| Custom Simscape component vs MATLAB | 0.05 µA | < 0.001 % |
| ngspice-47 diode subcircuit vs MATLAB | 8.7 µA | < 0.0001 % (same 10 mV grid) |

Note: in 5-parameter mode the Solar Cell block has no shunt resistance; the first run showed a constant offset equal to V/R_sh. The 8-parameter mode with I_s2 = 0 includes it. ngspice needed `RELTOL=1e-7`: with the default 1e-3 the DC solution near the MPP was off by about 1 mA.

### 3. Partial shading with bypass diodes ([string_shading_mpp_matlab.csv](results/string_shading_mpp_matlab.csv), [spice_vs_matlab.csv](results/spice_vs_matlab.csv))

10-cell string, 1367 W/m², 28 °C. Bypass diode assumed IS = 1e-12 A, N = 1 (≈ 0.70 V at 620 mA; the datasheet gives a typical V_f of 0.8 V at 620 mA, 25 °C).

| Case | P_max MATLAB | P_max ngspice | Local maxima in P–V |
|---|---|---|---|
| Uniform | 28.08 W | 28.08 W | 1 |
| One cell at 20 % | 24.44 W | 24.44 W | 2 |
| Three cells at 50 % | 17.20 W | 17.19 W | 2 |

Max string-current difference MATLAB vs ngspice: 0.39 mA (set by the 1 mA current grid of the MATLAB curve). A hill-climbing MPPT can lock onto the lower peak in the shaded cases; global MPPT is not implemented here.

![shading](results/fig_string_shading.png) ![spice](results/fig_spice_vs_matlab.png)

### 4. Orbit and eclipse ([orbit_geometry.csv](results/orbit_geometry.csv), [eclipse_vs_beta.csv](results/eclipse_vs_beta.csv))

r = R_E + h = 6878.1 km; T = 2π√(r³/μ) = **94.62 min**.
Eclipse fraction, cylindrical shadow: f = (1/π)·acos(√(h² + 2R_E·h) / (r·cos β)) = (1/π)·acos(2574.5 / 6878.1) = **0.3779 → 35.75 min** at β = 0°.
The conical shadow function gives 0.37789 (fraction of time with less than half the solar disk visible), 8.4 s of penumbra per transition.

| β (deg) | 0 | 30 | 60 | 66 | 70 |
|---|---|---|---|---|---|
| Eclipse (min) | 35.75 | 33.85 | 21.83 | 12.11 | 0 |

One-node array temperature over the orbit: **−97.5 °C to +39.9 °C** (assumed emissivity, heat capacity and Earth-IR view factor; see limitations).

![orbit](results/fig_orbit_environment.png)

### 5. MPPT tracking over one orbit ([mppt_tracking.csv](results/mppt_tracking.csv))

Simscape averaged buck (L = 47 µH, C_in = 220 µF, battery held at 15.0 V for this study), MPPT at 10 Hz with a 0.004 duty step, one full orbit starting at mid-eclipse (3 runs, 231 s wall clock on a laptop). Tracking efficiency = ∫V·I dt / ∫P_mp(G(t), T(t)) dt.

| Algorithm | Whole orbit | Eclipse exit (−30 s … +60 s) | First 10 min after exit | Eclipse entry (−60 s … +30 s) |
|---|---|---|---|---|
| Perturb & observe | **99.82 %** | 97.97 % | 99.56 % | 99.88 % |
| Incremental conductance (textbook dead bands) | 90.91 % | 98.00 % | 99.58 % | 88.03 % |
| Incremental conductance + re-probe after 1 s idle | **99.88 %** | 97.61 % | 99.59 % | 99.95 % |

Energy delivered per orbit: 54.80 / 49.91 / 54.84 Wh of 54.90 Wh available.

The textbook IncCond stops perturbing when |dV| and |dI| fall inside its dead bands. As the array warms at a fixed duty cycle the MPP drifts, but each 0.1 s change is below the threshold, so the tracker stays put and loses about 9 % of the orbit energy. Forcing one probe step after 10 idle updates fixes it.

![mppt exit](results/fig_mppt_eclipse_exit.png)
![mppt orbit](results/fig_mppt_orbit.png)

### 6. Power budget, battery DoD and margin over 15 orbits ([margin_table.csv](results/margin_table.csv), [load_budget.csv](results/load_budget.csv), [power_budget_per_orbit_BOL.csv](results/power_budget_per_orbit_BOL.csv))

Assumed load list (design inputs, not results). Window loads are placed for the worst case: the S-band pass starts at eclipse entry.

| Load | Power | Schedule | Orbit average |
|---|---|---|---|
| OBC | 1.5 W | continuous | 1.50 W |
| EPS controller + telemetry | 0.8 W | continuous | 0.80 W |
| GNSS receiver | 1.0 W | continuous | 1.00 W |
| ADCS (wheels + sensors) | 4.5 W | continuous | 4.50 W |
| UHF receiver | 0.5 W | continuous | 0.50 W |
| UHF beacon TX | 4.0 W | 10 s every 100 s | 0.40 W |
| S-band downlink TX | 20 W | 10 min from eclipse entry | 2.11 W |
| Payload imager | 30 W | 15 min centred on orbit noon | 4.75 W |
| Battery heater | 3.0 W | 60 % duty, eclipse only | 0.68 W |
| **Total at loads** | | | **16.25 W** |

Chain: array P_mp × η_track (P&O result above) × 0.95 (assumed MPPT converter efficiency) → bus; loads ÷ 0.90 (assumed POL efficiency). Battery 4S3P of the 0.85 Ah cell (2.55 Ah).

| Per orbit, steady state | BOL | EOL (1E15) |
|---|---|---|
| Array energy available at bus | 52.05 Wh (33.0 W avg) | 45.79 Wh (29.0 W avg) |
| Load energy at bus | 28.47 Wh (18.05 W avg) | 28.47 Wh |
| Battery I²R losses | 0.36 Wh | 0.37 Wh |
| Eclipse load energy at bus | 10.65 Wh | 10.65 Wh |
| **Power margin** = (available − load − battery loss) / (load + battery loss) | **+80.5 %** | **+58.8 %** |
| **Max depth of discharge** | **27.5 %** | **28.0 %** |
| Bus voltage range | 15.40–16.40 V | 15.38–16.40 V |
| Within 12.0–16.4 V window / brownout | yes / none | yes / none |

DoD reaches a periodic steady state after the second orbit (orbit-to-orbit SOC drift −0.05 %). Energy bookkeeping over 15 orbits: array − load − battery-terminal energy closes to 1e-10 Wh (a bookkeeping identity, since array power used is defined as load minus battery power; it only checks the summation), and the battery's OCV-weighted charge matches the stored-energy change from the OCV(SOC) curve to 0.004 Wh ([energy_balance_BOL.csv](results/energy_balance_BOL.csv)).

![budget](results/fig_power_budget.png)
![dod](results/fig_dod_orbits.png)

### 7. 5 V POL regulation ([pol_design.csv](results/pol_design.csv), [pol_regulation.csv](results/pol_regulation.csv))

Averaged buck, L = 10 µH, C = 100 µF (ESR 10 mΩ), LC resonance 5.03 kHz. PIDF tuned with `pidtune` for a 10 kHz crossover and a 60° phase-margin target. Load step 1 A → 3 A → 1 A.

| Bus voltage | Crossover | Phase margin | Undershoot | Back within ±1 % | Static error |
|---|---|---|---|---|---|
| 12.0 V | 8.59 kHz | 56.4° | 264 mV | 131 µs | < 1 µV |
| 16.4 V | 10.0 kHz | 60.0° | 222 mV | 118 µs | < 1 µV |

The open-loop control-to-output response was also run in ngspice `.ac`: peak 40.33 dB at 5.01 kHz, max difference from the MATLAB state-space model 6e-10 dB and 3.5e-9°.

![pol](results/fig_pol_load_step.png)

## How to run

Requirements: MATLAB R2026b with Simulink, Simscape, Simscape Electrical, Control System Toolbox and Optimization Toolbox; Python ≥ 3.10; ngspice. Local results were produced with the official ngspice-47 64-bit Windows build (`ngspice-47_64.7z` from the ngspice SourceForge release folder, used unpacked without installation); CI uses the Ubuntu 24.04 apt package.

```bash
# all MATLAB/Simulink results (about 15 min; the three one-orbit MPPT runs take most of it)
matlab -batch "addpath('matlab/scripts'); run_all"
# or one stage: "pv", "orbit", "mppt", "budget", "pol"
matlab -batch "addpath('matlab/scripts'); run_all('pol')"

# MATLAB unit tests -> results/matlab_test_results.txt
matlab -batch "addpath('matlab/scripts'); run_tests"

# ngspice cross-checks (set NGSPICE=/path/to/ngspice if it is not on PATH)
python -m pip install numpy matplotlib pytest ruff
python -m spice.epsspice.compare
pytest
```

The Simulink models (`pv_iv_sweep`, `mppt_buck_avg`, `pol_buck_avg`) are generated by the `build_*_model.m` functions into `models/` (not committed). Simulink cache files go to the system temp folder.

## Tests

- **MATLAB (`matlab/tests`, matlab.unittest): 43 tests, 43 passed**, run locally on MATLAB R2026b Update 3. Summary saved in [results/matlab_test_results.txt](results/matlab_test_results.txt). They check the datasheet fit (I_sc, V_oc, P_mp, temperature coefficients), the I(V) residual, bypass-diode clamping, Kepler period, eclipse fraction (analytic vs shadow function at three β), battery OCV endpoints, exact coulomb counting, CC and CV limits, RC relaxation, power-budget energy closure, SOC and bus-voltage bounds, MPPT convergence for all three algorithms, POL phase margin, and two Simscape runs (Solar Cell block vs analytic; POL load step).
- **Python (`spice/tests`, pytest): 49 tests**: wrdata parsing, netlist generation, an ngspice run of the cell at the reference condition against the datasheet, and checks that every committed results file exists, parses and is self-consistent (including that the MATLAB summary reports 0 failures).
- **CI** (`.github/workflows/ci.yml`, Ubuntu 24.04): GitHub runners have no MATLAB, so CI runs ruff and pytest, installs ngspice from apt, and re-runs every ngspice analysis against the committed MATLAB exports with the same tolerances.

## Design notes

- **One temperature law everywhere.** The cell uses the SPICE diode law (I₀ ∝ (T/T_ref)^(XTI/n)·exp((T/T_ref − 1)·E_G/(n·V_t))), which the Simscape Solar Cell block and ngspice also use. That makes the three-tool comparison an exact check rather than a fit-quality argument.
- **Averaged converter.** An orbit is 5677 s; a switching model would need sub-µs steps. The averaged model keeps the LC dynamics and the MPPT loop while dropping ripple and switching losses (efficiency is a separate 95 % factor in the budget).
- **Blocking diode.** The averaged buck is bidirectional; without an output diode the battery back-fed the dark array during eclipse. A PWL diode (V_f 0.3 V) models the usual blocking/OR-ing element.
- **Unit delay in the MPPT loop.** A MATLAB Function block with persistent state cannot sit in an algebraic loop with the Simscape network; one sample of delay breaks the loop and models controller latency.
- **Battery-dominated bus.** Bus voltage equals battery voltage (12.0–16.4 V for 4S); every load has a POL regulator. When CC or CV limits are active the MPPT backs off and array power is curtailed.

## Limitations

- Simulation only — no hardware. Parameters come from datasheets and a paper, not measurements.
- Converters are **averaged models**: no switching ripple, EMI, device losses or startup sequencing; converter efficiencies are fixed assumptions (95 % MPPT, 90 % POL).
- **No radiation-degradation model**: EOL is the datasheet's 1E15 e⁻/cm² column applied as a scenario.
- **Thermal model is one node** with assumed emissivity (0.85), heat capacity (2500 J/m²K) and Earth-IR view factor (0.3); no albedo, no conduction to the bus. The datasheet temperature coefficients are specified for 28–140 °C; the model extrapolates them to the cold eclipse-exit temperatures.
- R_sh = 1000 Ω is assumed (no datasheet value). Bypass-diode Shockley parameters are assumed (V_f ≈ 0.70 V at 620 mA vs the datasheet typical 0.8 V).
- Battery: one cell type from Chen & Rincón-Mora (850 mAh polymer Li-ion, room temperature), same parameters for charge and discharge, no temperature or ageing effects, perfectly balanced cells.
- The array is assumed sun-pointing (no cosine or attitude losses), β fixed at 0° for the whole run, Sun direction fixed.
- The load list and duty cycles are illustrative design inputs, not a specific mission.
- MPPT runs hold the battery at a fixed 15.0 V; the budget then uses the resulting tracking efficiency as a constant factor.
- No global MPPT for multi-peak (shaded) curves.

## References

1. AZUR SPACE Solar Power GmbH, *TJ 3G30-Advanced (6x12) – 30% Triple-Junction Bare Solar Cells & Assemblies*, datasheet DB 00010893-01, issue date 11-Apr-2025. Values used: CIC columns BOL and 1E15, temperature coefficients, absorptivity 0.91 (threshold value), bypass diode typical V_f 0.8 V at 620 mA. A later issue (DB 00010893-02, 24-Mar-2026) exists; the values here are from issue 01.
2. M. Chen and G. A. Rincón-Mora, "Accurate electrical battery model capable of predicting runtime and I–V performance," *IEEE Trans. Energy Conversion*, vol. 21, no. 2, pp. 504–511, 2006 (Eqs. 2–7; 850 mAh cell; 4.1 V CV charge).
3. O. Montenbruck and E. Gill, *Satellite Orbits: Models, Methods and Applications*, Springer, 2000, Sec. 3.4.2 (conical shadow model).
4. J. R. Wertz and W. J. Larson (eds.), *Space Mission Analysis and Design*, 3rd ed., Microcosm, 1999, Ch. 5 (eclipse geometry) and Ch. 11 (power subsystem).
5. G. Kopp and J. L. Lean, "A new, lower value of total solar irradiance: Evidence and climate significance," *Geophys. Res. Lett.*, 38, L01706, 2011 (S₀ = 1361 W/m²).
6. MathWorks, Simscape Electrical *Solar Cell* block documentation (5- and 8-parameter models, temperature dependence).
7. ngspice User's Manual, version 47 (diode model temperature equations, `wrdata`).
8. T. Esram and P. L. Chapman, "Comparison of photovoltaic array maximum power point tracking techniques," *IEEE Trans. Energy Conversion*, vol. 22, no. 2, pp. 439–449, 2007 (P&O and IncCond).

## Docs

- [Design notes](docs/DESIGN_NOTES.md): pipeline, key equations, design choices and where each result comes from.

## License

MIT, see [LICENSE](LICENSE).
