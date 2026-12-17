function T = pv_iv_simscape(p, cases, modelDir)
%PV_IV_SIMSCAPE Run the pv_iv_sweep model for each (G, T) case and compare
%   both Simscape implementations with the analytic MATLAB model.
%   cases: N x 2 array [G (W/m^2), T (degC)]. Returns a table with max/RMS
%   current error per case and the curves in T.Properties.UserData.
if nargin < 3, modelDir = tempdir; end
mdl = epsim.build_pv_iv_model(modelDir);
Ts_log = 1e-3; V0 = -0.3; Vslope = 3.9;    % sweep -0.3 V -> 3.6 V in 1 s
for k = size(cases, 1):-1:1
    si(k) = Simulink.SimulationInput(mdl);
    si(k) = si(k).setVariable("G", cases(k,1)).setVariable("T_C", cases(k,2)) ...
        .setVariable("Ts_log", Ts_log).setVariable("V0", V0).setVariable("Vslope", Vslope) ...
        .setVariable("p_I0", p.I0).setVariable("p_Iph", p.Iph).setVariable("p_Gref", p.G_ref) ...
        .setVariable("p_n", p.n).setVariable("p_Rs", p.Rs).setVariable("p_Rsh", p.Rsh) ...
        .setVariable("p_TIPH1", p.TIPH1).setVariable("p_EG", p.EG).setVariable("p_XTI", p.XTI) ...
        .setVariable("p_Tref_C", p.T_ref - 273.15);
end
out = sim(si, "ShowProgress", "off", "UseFastRestart", "off");
rows = cell(size(cases,1), 1); curves = struct([]);
for k = 1:size(cases, 1)
    if ~isempty(out(k).ErrorMessage), error("epsim:pv_iv_simscape:sim", "%s", out(k).ErrorMessage); end
    V = out(k).V(:); IA = -out(k).IA(:); IB = -out(k).IB(:);   % sensor reads current INTO the cell
    q = epsim.pv_cell_at(p, cases(k,1), cases(k,2) + 273.15);
    Ian = epsim.pv_cell_current(V, q);
    m = V >= 0 & Ian >= -0.05;                          % first quadrant (+ small margin)
    eA = IA(m) - Ian(m); eB = IB(m) - Ian(m);
    [Pmp_an] = epsim.pv_mpp(q);
    rows{k} = [cases(k,:), max(abs(eA)), sqrt(mean(eA.^2)), max(abs(eB)), sqrt(mean(eB.^2)), ...
        max(V(m).*IA(m)), max(V(m).*IB(m)), Pmp_an];
    curves(k).G = cases(k,1); curves(k).T_C = cases(k,2);
    curves(k).V = V; curves(k).I_block = IA; curves(k).I_custom = IB; curves(k).I_analytic = Ian;
end
T = array2table(vertcat(rows{:}), "VariableNames", ["G_Wm2", "T_C", "maxErr_block_A", "rmsErr_block_A", ...
    "maxErr_custom_A", "rmsErr_custom_A", "Pmp_block_W", "Pmp_custom_W", "Pmp_analytic_W"]);
T.Properties.UserData = curves;
close_system(mdl, 0);
end
