function run_all(stage)
%RUN_ALL Regenerate every MATLAB/Simulink result under results/.
%   run_all            - everything (about 15 min on a laptop)
%   run_all("pv")      - one stage: "pv", "orbit", "mppt", "budget", "pol"
%   From a shell:  matlab -batch "addpath('matlab/scripts'); run_all"
if nargin < 1, stage = "all"; end
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
addpath(fullfile(root, "matlab"));
epsim.guard_path();
res = fullfile(root, "results"); exp = fullfile(res, "matlab_export"); mdlDir = fullfile(root, "models");
if ~isfolder(res), mkdir(res); end
if ~isfolder(exp), mkdir(exp); end
if ~isfolder(mdlDir), mkdir(mdlDir); end
cache = fullfile(tempdir, "smallsat_eps_sim_cache");
if ~isfolder(cache), mkdir(cache); end
Simulink.fileGenControl("set", "CacheFolder", cache, "CodeGenFolder", cache, "createDir", true);
set(groot, "defaultFigureVisible", "off");
cfg = epsim.default_config();
writelines(sprintf("MATLAB %s", version), fullfile(res, "matlab_version.txt"));

if any(stage == ["all", "pv"]),     stage_pv(res, exp, mdlDir, cfg); end
if any(stage == ["all", "orbit"]),  stage_orbit(res, cfg); end
if any(stage == ["all", "mppt"]),   stage_mppt(res, mdlDir, cfg); end
if any(stage == ["all", "budget"]), stage_budget(res, cfg); end
if any(stage == ["all", "pol"]),    stage_pol(res, exp, mdlDir); end
end

% ======================================================================
function stage_pv(res, exp, mdlDir, cfg)
rows = {};
for cond = ["BOL", "EOL"]
    ds = epsim.cell_datasheet(cond);
    p = epsim.fit_single_diode(ds);
    q = epsim.pv_cell_at(p, ds.G_ref, ds.T_ref);
    [Pm, Vm, Im] = epsim.pv_mpp(q);
    Voc = fzero(@(V) epsim.pv_cell_current(V, q), [0 4]);
    Isc = epsim.pv_cell_current(0, q);
    q2 = epsim.pv_cell_at(p, ds.G_ref, ds.T_ref + 50);
    [~, Vm2, Im2] = epsim.pv_mpp(q2);
    Voc2 = fzero(@(V) epsim.pv_cell_current(V, q2), [0 4]);
    Isc2 = epsim.pv_cell_current(0, q2);
    vals = {'Isc', ds.Isc, Isc, 'A'; 'Voc', ds.Voc, Voc, 'V'; 'Vmp', ds.Vmp, Vm, 'V'; ...
            'Imp', ds.Imp, Im, 'A'; 'Pmp', ds.Pmp, Pm, 'W'; ...
            'dVoc/dT', ds.dVoc_dT*1e3, (Voc2 - Voc)/50*1e3, 'mV/K'; ...
            'dIsc/dT', ds.dIsc_dT*1e3, (Isc2 - Isc)/50*1e3, 'mA/K'; ...
            'dVmp/dT', ds.dVmp_dT*1e3, (Vm2 - Vm)/50*1e3, 'mV/K'; ...
            'dImp/dT', ds.dImp_dT*1e3, (Im2 - Im)/50*1e3, 'mA/K'};
    for j = 1:size(vals, 1)
        rows(end+1, :) = {char(cond), vals{j,1}, vals{j,2}, vals{j,3}, ...
            100*(vals{j,3} - vals{j,2})/vals{j,2}, vals{j,4}}; %#ok<AGROW>
    end
    P.(cond) = p;
end
T = cell2table(rows, "VariableNames", ["condition", "quantity", "datasheet", "model", "error_pct", "unit"]);
writetable(T, fullfile(res, "pv_datasheet_vs_model.csv"));
fp = table(["BOL"; "EOL"], [P.BOL.Iph; P.EOL.Iph], [P.BOL.I0; P.EOL.I0], [P.BOL.n; P.EOL.n], ...
    [P.BOL.Rs; P.EOL.Rs], [P.BOL.Rsh; P.EOL.Rsh], [P.BOL.EG; P.EOL.EG], [P.BOL.XTI; P.EOL.XTI], ...
    [P.BOL.TIPH1; P.EOL.TIPH1], [P.BOL.G_ref; P.EOL.G_ref], [P.BOL.T_ref; P.EOL.T_ref], ...
    'VariableNames', ["condition", "Iph_A", "I0_A", "n", "Rs_ohm", "Rsh_ohm", "EG_V", "XTI", "TIPH1_perK", "Gref_Wm2", "Tref_K"]);
writetable(fp, fullfile(res, "pv_fit_params.csv"));
d = epsim.bypass_diode();
writetable(table(d.IS, d.N, 'VariableNames', ["IS_A", "N"]), fullfile(res, "bypass_diode_params.csv"));

% Simscape cross-check: Solar Cell block and custom component vs analytic
p = P.BOL;
cases = [1367 28; 1000 28; 500 28; 250 28; 1367 -40; 1367 0; 1367 80; 1367 120];
S = epsim.pv_iv_simscape(p, cases, mdlDir);
writetable(S, fullfile(res, "pv_simscape_vs_analytic.csv"));
curves = S.Properties.UserData;

% analytic curves on the ngspice grid, for the SPICE comparison
Vg = (-0.3:0.01:3.6)';
E = table();
for k = 1:size(cases, 1)
    q = epsim.pv_cell_at(p, cases(k,1), cases(k,2) + 273.15);
    E = [E; table(repmat(k, numel(Vg), 1), repmat(cases(k,1), numel(Vg), 1), repmat(cases(k,2), numel(Vg), 1), ...
        Vg, epsim.pv_cell_current(Vg, q), 'VariableNames', ["case", "G_Wm2", "T_C", "V", "I"])]; %#ok<AGROW>
end
writetable(E, fullfile(exp, "cell_iv_analytic.csv"));

% partial shading of one string (10 cells, bypass diode per cell)
shade = {"uniform", 1367*ones(1, 10); "one_cell_20pct", [1367*ones(1, 9) 0.2*1367]; ...
         "three_cells_50pct", [1367*ones(1, 7) 0.5*1367*ones(1, 3)]};
Ist = linspace(-0.05, 1.25, 1301)';
SH = table(); SM = table();
for k = 1:size(shade, 1)
    [Vs, Is] = epsim.pv_string_iv(p, shade{k, 2}, p.T_ref, Ist);
    SH = [SH; table(repmat(string(shade{k,1}), numel(Is), 1), Is, Vs, 'VariableNames', ["case", "I", "V"])]; %#ok<AGROW>
    Pst = Vs.*Is; m = Vs > 0 & Is > 0;
    [Pg, ig] = max(Pst.*m);
    % local peaks of P(V) along the curve
    pk = find(islocalmax(Pst) & m);
    SM = [SM; table(string(shade{k,1}), Pg, Vs(ig), Is(ig), numel(pk), ...
        'VariableNames', ["case", "Pmax_W", "Vmp_V", "Imp_A", "n_local_maxima"])]; %#ok<AGROW>
end
writetable(SH, fullfile(exp, "string_shading_matlab.csv"));
writetable(SM, fullfile(res, "string_shading_mpp_matlab.csv"));
SG = table(); for k = 1:size(shade,1), SG = [SG; table(repmat(string(shade{k,1}),10,1), (1:10)', shade{k,2}', 'VariableNames', ["case","cell","G_Wm2"])]; end %#ok<AGROW>
writetable(SG, fullfile(exp, "shading_cases.csv"));

% figures: I-V and P-V vs irradiance and temperature
f = newfig([100 100 1100 420]);
subplot(1, 2, 1); hold on; grid on;
for k = [1 2 3 4]
    c = curves(k); m = c.V >= 0 & c.I_analytic >= 0;
    plot(c.V(m), c.I_analytic(m), "LineWidth", 1.4, "DisplayName", sprintf("%g W/m^2 (analytic)", c.G));
    plot(c.V(m), c.I_block(m), "k:", "HandleVisibility", "off");
end
xlabel("Cell voltage (V)"); ylabel("Cell current (A)"); title("I-V vs irradiance, 28 °C (dotted: Simscape Solar Cell)");
legend("Location", "southwest");
subplot(1, 2, 2); hold on; grid on;
for k = [5 6 1 7 8]
    c = curves(k); m = c.V >= 0 & c.I_analytic >= 0;
    plot(c.V(m), c.V(m).*c.I_analytic(m), "LineWidth", 1.4, "DisplayName", sprintf("%g °C", c.T_C));
    plot(c.V(m), c.V(m).*c.I_block(m), "k:", "HandleVisibility", "off");
end
xlabel("Cell voltage (V)"); ylabel("Cell power (W)"); title("P-V vs temperature, 1367 W/m^2");
legend("Location", "northwest");
exportgraphics(f, fullfile(res, "fig_pv_iv_pv.png"), "Resolution", 130); close(f);

f = newfig([100 100 1100 420]);
cs = unique(SH.case, "stable");
for k = 1:numel(cs)
    s = SH(SH.case == cs(k), :); m = s.V > -8;
    subplot(1, 2, 1); hold on; grid on; plot(s.V(m), s.I(m), "LineWidth", 1.4, "DisplayName", strrep(cs(k), "_", " "));
    subplot(1, 2, 2); hold on; grid on; m2 = s.V > 0 & s.I > 0; plot(s.V(m2), s.V(m2).*s.I(m2), "LineWidth", 1.4, "DisplayName", strrep(cs(k), "_", " "));
end
subplot(1, 2, 1); xlabel("String voltage (V)"); ylabel("String current (A)"); title("10-cell string, bypass diodes, 28 °C"); legend("Location", "southwest");
subplot(1, 2, 2); xlabel("String voltage (V)"); ylabel("String power (W)"); title("P-V: shading creates multiple maxima"); legend("Location", "northwest");
exportgraphics(f, fullfile(res, "fig_string_shading.png"), "Resolution", 130); close(f);
fprintf("[pv] done\n");
end

% ======================================================================
function stage_orbit(res, cfg)
o = epsim.orbit_params(cfg.h, cfg.beta_deg);
dt = 0.1; t = (0:dt:o.T)'; nu = epsim.shadow_function(t, o);
umb = mean(nu == 0); pen = sum(nu > 0 & nu < 1)*dt;
ecl_num = mean(nu < 0.5);
p = epsim.fit_single_diode(epsim.cell_datasheet());
env = epsim.orbit_environment(cfg, p);
T = table(cfg.h/1e3, cfg.beta_deg, o.T/60, o.eclipse_fraction, o.T_eclipse/60, ecl_num, umb, pen/2, ...
    min(env.T) - 273.15, max(env.T) - 273.15, ...
    'VariableNames', ["altitude_km", "beta_deg", "period_min", "eclipse_frac_cylindrical", "eclipse_min_cylindrical", ...
    "eclipse_frac_conical_nu_lt_0p5", "umbra_frac_conical", "penumbra_s_per_transition", "array_Tmin_C", "array_Tmax_C"]);
writetable(T, fullfile(res, "orbit_geometry.csv"));
% beta sweep
B = table();
for b = [0 15 30 45 60 66 70]
    ob = epsim.orbit_params(cfg.h, b); nb = epsim.shadow_function(t, ob);
    B = [B; table(b, ob.eclipse_fraction, mean(nb < 0.5), ob.T_eclipse/60, ...
        'VariableNames', ["beta_deg", "eclipse_frac_cylindrical", "eclipse_frac_conical", "eclipse_min_cylindrical"])]; %#ok<AGROW>
end
writetable(B, fullfile(res, "eclipse_vs_beta.csv"));
% orbit environment figure
f = newfig([100 100 900 520]);
tm = env.t/60;
subplot(3, 1, 1); plot(tm, env.G, "LineWidth", 1.3); grid on; ylabel("G (W/m^2)"); title(sprintf("%.0f km circular LEO, beta = %g°: one orbit from orbit noon", cfg.h/1e3, cfg.beta_deg));
subplot(3, 1, 2); plot(tm, env.T - 273.15, "LineWidth", 1.3); grid on; ylabel("Array T (°C)");
subplot(3, 1, 3); plot(tm, cfg.Ns*cfg.Np*env.Pmp_cell, "LineWidth", 1.3); grid on; ylabel("Array P_{mp} (W)"); xlabel("Time (min)");
exportgraphics(f, fullfile(res, "fig_orbit_environment.png"), "Resolution", 130); close(f);
fprintf("[orbit] done\n");
end

% ======================================================================
function stage_mppt(res, mdlDir, cfg)
p = epsim.fit_single_diode(epsim.cell_datasheet());
env = epsim.orbit_environment(cfg, p);
tic; R = epsim.mppt_simscape(env, p, cfg, [1 2 3], modelDir=mdlDir); wall = toc;
o = env.o; t_exit = o.T_eclipse/2; t_entry = o.T - o.T_eclipse/2;
names = ["P&O", "IncCond", "IncCond-reprobe"];
rows = zeros(3, 7);
for k = 1:3
    r = R(k); P = r.V.*r.I; dt = r.t(2) - r.t(1);
    E_ref = trapz(r.t, r.Pmp);
    win = @(a, b) r.t >= a & r.t < b;
    eta = @(m) sum(P(m))/sum(r.Pmp(m));
    rows(k, :) = [r.E(end)/E_ref, eta(r.Pmp > 0), eta(win(t_exit - 30, t_exit + 60)), ...
        eta(win(t_exit, t_exit + 600)), eta(win(t_entry - 60, t_entry + 30)), r.E(end)/3600, E_ref/3600];
    tr = table(r.t, r.G, r.T - 273.15, r.V, r.I, r.D, r.Pmp, 'VariableNames', ["t_s", "G_Wm2", "Tarr_C", "Vpv_V", "Ipv_A", "D", "Pmp_W"]);
    writetable(tr(1:10:end, :), fullfile(res, "mppt_trace_" + lower(erase(names(k), "&")) + ".csv"));
end
M = table(names', rows(:,1), rows(:,2), rows(:,3), rows(:,4), rows(:,5), rows(:,6), rows(:,7), ...
    'VariableNames', ["algorithm", "eta_orbit_energy", "eta_sunlit_sampled", "eta_eclipse_exit_window", ...
    "eta_first_10min_after_exit", "eta_eclipse_entry_window", "E_pv_Wh", "E_mpp_Wh"]);
writetable(M, fullfile(res, "mppt_tracking.csv"));
writelines(sprintf("MPPT Simscape runs (3 x one orbit, %.0f s each): %.0f s wall clock", o.T, wall), fullfile(res, "mppt_runtime.txt"));
% figure: eclipse exit
f = newfig([100 100 1000 650]);
w = R(1).t >= t_exit - 20 & R(1).t <= t_exit + 900;
subplot(3, 1, 1); hold on; grid on;
plot(R(1).t(w) - t_exit, R(1).Pmp(w), "k", "LineWidth", 1.6, "DisplayName", "P_{mp} available");
plot(R(1).t(w) - t_exit, R(1).V(w).*R(1).I(w), "LineWidth", 1.0, "DisplayName", "P&O");
plot(R(2).t(w) - t_exit, R(2).V(w).*R(2).I(w), "--", "LineWidth", 1.0, "DisplayName", "IncCond");
plot(R(3).t(w) - t_exit, R(3).V(w).*R(3).I(w), ":", "LineWidth", 1.2, "DisplayName", "IncCond-reprobe");
ylabel("Array power (W)"); legend("Location", "southeast"); title("Eclipse exit: cold array warming up (t = 0 at umbra exit)");
subplot(3, 1, 2); hold on; grid on;
plot(R(1).t(w) - t_exit, cfg.Ns*env.tbl.V_at(R(1).G(w), R(1).T(w)), "k", "LineWidth", 1.6, "DisplayName", "V_{mp}");
plot(R(1).t(w) - t_exit, R(1).V(w), "DisplayName", "P&O"); plot(R(2).t(w) - t_exit, R(2).V(w), "--", "DisplayName", "IncCond");
plot(R(3).t(w) - t_exit, R(3).V(w), ":", "LineWidth", 1.2, "DisplayName", "IncCond-reprobe");
ylabel("Array voltage (V)"); legend("Location", "northeast");
subplot(3, 1, 3); plot(R(1).t(w) - t_exit, R(1).T(w) - 273.15, "LineWidth", 1.3); grid on;
ylabel("Array T (°C)"); xlabel("Time after eclipse exit (s)");
exportgraphics(f, fullfile(res, "fig_mppt_eclipse_exit.png"), "Resolution", 130); close(f);
f = newfig([100 100 1000 380]); hold on; grid on;
for k = 1:3
    r = R(k); s1 = r.Pmp > 0; ratio = movmean(r.V.*r.I, 600)./movmean(r.Pmp, 600);
    plot(r.t(s1)/60, 100*ratio(s1), "LineWidth", 1.2, "DisplayName", names(k));
end
xlabel("Time from mid-eclipse (min)"); ylabel("Tracking efficiency, 60 s mean (%)");
title("MPPT tracking over the sunlit arc (Simscape average model)"); legend("Location", "southwest");
exportgraphics(f, fullfile(res, "fig_mppt_orbit.png"), "Resolution", 130); close(f);
fprintf("[mppt] done\n");
end

% ======================================================================
function stage_budget(res, cfg)
M = readtable(fullfile(res, "mppt_tracking.csv"), "TextType", "string");
cfg.eta_track = M.eta_orbit_energy(M.algorithm == "P&O");
L = epsim.load_table();
rows = {};
for cond = ["BOL", "EOL"]
    c = cfg; c.condition = cond;
    r = epsim.run_power_budget(c);
    writetable(r.per_orbit, fullfile(res, "power_budget_per_orbit_" + cond + ".csv"));
    S = r.per_orbit; last = S(end, :);
    o = r.o;
    E_load_orbit = last.E_load_bus_Wh;
    E_avail = last.E_avail_Wh;
    E_ecl = sum(r.P_load_bus(r.in_ecl & r.t >= (c.N_orbits - 1)*o.T))*c.dt/3600;
    losses = r.balance.E_loss_Wh/c.N_orbits;
    margin = (E_avail - E_load_orbit - losses)/(E_load_orbit + losses);
    rows(end+1, :) = {char(cond), E_avail, E_avail/(o.T/3600), last.E_array_used_Wh, E_load_orbit, E_load_orbit/(o.T/3600), ...
        losses, 100*margin, E_ecl, 100*max(S.DoD_max), min(S.Vbus_min), max(S.Vbus_max), ...
        any(r.brownout), all(S.Vbus_min >= c.bus_min) && all(S.Vbus_max <= c.bus_max + 1e-6), ...
        100*(S.soc_end(end) - S.soc_end(end-1))}; %#ok<AGROW>
    B = struct2table(r.balance);
    writetable(B, fullfile(res, "energy_balance_" + cond + ".csv"));
    if cond == "BOL"
        % load list with orbit-average power
        k = r.t >= (c.N_orbits - 1)*o.T;
        avg = mean(r.per_load(k, :), 1)';
        LT = L(:, ["name", "P_W", "mode", "on_s", "period_s", "start"]);
        LT.orbit_avg_W = avg; LT.duty_pct = 100*avg./L.P_W;
        writetable(LT, fullfile(res, "load_budget.csv"));
        plot_budget(r, res);
    end
end
T = cell2table(rows, "VariableNames", ["condition", "E_avail_Wh_per_orbit", "P_avail_orbit_avg_W", "E_array_used_Wh_per_orbit", ...
    "E_load_bus_Wh_per_orbit", "P_load_bus_orbit_avg_W", "battery_loss_Wh_per_orbit", "power_margin_pct", ...
    "eclipse_load_Wh", "DoD_max_pct", "Vbus_min_V", "Vbus_max_V", "brownout", "bus_in_window", "soc_drift_last_orbit_pct"]);
writetable(T, fullfile(res, "margin_table.csv"));
writetable(struct2table(rmfield(cfg, "condition")), fullfile(res, "budget_config.csv"));
fprintf("[budget] done\n");
end

function plot_budget(r, res)
k = r.t <= 3*r.o.T; tm = r.t(k)/60;
f = newfig([100 100 1000 700]);
subplot(4, 1, 1); hold on; grid on;
plot(tm, r.P_avail(k), "DisplayName", "array available (at bus)"); plot(tm, r.P_arr(k), "DisplayName", "array used");
plot(tm, r.P_load_bus(k), "DisplayName", "load (at bus)"); ylabel("Power (W)"); legend("Location", "eastoutside");
title("Power budget, first 3 orbits (BOL, beta = 0°)");
subplot(4, 1, 2); plot(tm, 100*r.soc(k), "LineWidth", 1.3); grid on; ylabel("SOC (%)");
subplot(4, 1, 3); plot(tm, r.Vbus(k), "LineWidth", 1.3); grid on; ylabel("Bus V (V)");
yline([r.cfg.bus_min r.cfg.bus_max], "r--");
subplot(4, 1, 4); plot(tm, r.Ibat(k), "LineWidth", 1.3); grid on; ylabel("I_{bat} (A, +dis)"); xlabel("Time (min)");
exportgraphics(f, fullfile(res, "fig_power_budget.png"), "Resolution", 130); close(f);
f = newfig([100 100 800 350]);
S = r.per_orbit; plot(S.orbit, 100*S.DoD_max, "o-", "LineWidth", 1.3); grid on;
xlabel("Orbit"); ylabel("Max DoD in orbit (%)"); title("Depth of discharge over 15 orbits (BOL)");
exportgraphics(f, fullfile(res, "fig_dod_orbits.png"), "Resolution", 130); close(f);
end

% ======================================================================
function stage_pol(res, exp, mdlDir)
pp = epsim.pol_params();
d = epsim.pol_design(pp);
writetable(table(d.Kp, d.Ki, d.Kd, d.Tf, d.fc_Hz, d.PM_deg, d.fc12_Hz, d.PM12_deg, 1/(2*pi*sqrt(pp.L*pp.C)), ...
    'VariableNames', ["Kp", "Ki", "Kd", "Tf_s", "fc_Hz_16p4V", "PM_deg_16p4V", "fc_Hz_12V", "PM_deg_12V", "f0_LC_Hz"]), ...
    fullfile(res, "pol_design.csv"));
[T, tr] = epsim.pol_simscape(pp, d, [12.0 16.4], mdlDir);
writetable(T, fullfile(res, "pol_regulation.csv"));
% open-loop control-to-output response for the ngspice comparison
f = logspace(1, 6, 101)';
[mag, ph] = bode(d.G, 2*pi*f);
B = table(f, 20*log10(squeeze(mag)), squeeze(ph), 'VariableNames', ["f_Hz", "mag_dB", "phase_deg"]);
writetable(B, fullfile(exp, "pol_gvd_bode_matlab.csv"));
writetable(table(pp.Vin_design, pp.L, pp.RL, pp.C, pp.Resr, pp.Vref/pp.I_lo, ...
    'VariableNames', ["Vin_V", "L_H", "RL_ohm", "C_F", "Resr_ohm", "Rload_ohm"]), fullfile(exp, "pol_filter_params.csv"));
fg = newfig([100 100 900 420]); hold on; grid on;
for k = 1:numel(tr)
    plot(tr(k).t*1e3, tr(k).v, "LineWidth", 1.2, "DisplayName", sprintf("V_{bus} = %.1f V", tr(k).Vin));
end
yline(pp.Vref*[0.99 1.01], "k:", "HandleVisibility", "off");
xlim([2.5 6.5]); xlabel("Time (ms)"); ylabel("V_{out} (V)"); legend;
title(sprintf("5 V POL (average model): load step %.0f A -> %.0f A at 3 ms, back at 5 ms", pp.I_lo, pp.I_hi));
exportgraphics(fg, fullfile(res, "fig_pol_load_step.png"), "Resolution", 130); close(fg);
fprintf("[pol] done\n");
end

% ======================================================================
function f = newfig(pos)
%NEWFIG Invisible figure forced to the light theme (readable on a white page).
f = figure("Position", pos, "Visible", "off");
try
    theme(f, "light");
catch
end
end
