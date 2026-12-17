function [T, traces] = pol_simscape(pp, d, Vins, modelDir)
%POL_SIMSCAPE Load-step regulation check of the 5 V POL at several bus voltages.
if nargin < 4, modelDir = tempdir; end
mdl = epsim.build_pol_model(modelDir);
t_on = 3e-3; t_off = 5e-3; t_end = 7e-3; Ts_log = 1e-6;
for k = numel(Vins):-1:1
    si(k) = Simulink.SimulationInput(mdl);
    si(k) = si(k).setVariable("Vin", Vins(k)).setVariable("Vref", pp.Vref).setVariable("L_H", pp.L) ...
        .setVariable("RL", pp.RL).setVariable("C_F", pp.C).setVariable("Resr", pp.Resr) ...
        .setVariable("Rload", pp.Vref/pp.I_lo).setVariable("dI", pp.I_hi - pp.I_lo) ...
        .setVariable("t_on", t_on).setVariable("t_off", t_off).setVariable("t_end", t_end) ...
        .setVariable("Kp", d.Kp).setVariable("Ki", d.Ki).setVariable("Kd", d.Kd).setVariable("Tf", d.Tf).setVariable("tau_s", pp.tau_s) ...
        .setVariable("D_max", pp.D_max).setVariable("Ts_log", Ts_log);
end
out = sim(si, "ShowProgress", "off");
rows = zeros(numel(Vins), 8); traces = struct([]);
band = 0.01*pp.Vref;
for k = 1:numel(Vins)
    if ~isempty(out(k).ErrorMessage), error("epsim:pol_simscape:sim", "%s", out(k).ErrorMessage); end
    v = out(k).vout(:); t = (0:numel(v)-1)'*Ts_log;
    pre = t > t_on - 0.3e-3 & t < t_on;
    v_ss = mean(v(pre));
    a = t >= t_on & t < t_off; b = t >= t_off;
    under = v_ss - min(v(a)); over = max(v(b)) - v_ss;
    ts_on = settle(t(a), v(a), pp.Vref, band) - t_on;
    ts_off = settle(t(b), v(b), pp.Vref, band) - t_off;
    v_hi = mean(v(t > t_off - 0.3e-3 & t < t_off));
    rows(k,:) = [Vins(k), v_ss, under*1e3, ts_on*1e6, over*1e3, ts_off*1e6, (v_ss - pp.Vref)*1e3, (v_hi - pp.Vref)*1e3];
    traces(k).Vin = Vins(k); traces(k).t = t; traces(k).v = v; traces(k).d = out(k).duty(:);
end
T = array2table(rows, "VariableNames", ["Vin_V", "Vout_ss_V", "undershoot_mV", "settle_step_us", ...
    "overshoot_mV", "settle_release_us", "err_lo_mV", "err_hi_mV"]);
close_system(mdl, 0);
end

function ts = settle(t, v, vref, band)
out = abs(v - vref) > band;
i = find(out, 1, "last");
if isempty(i), ts = t(1); elseif i == numel(t), ts = NaN; else, ts = t(i + 1); end
end
