function pk = battery_pack(Ns, Np, opts)
%BATTERY_PACK Ns-series x Np-parallel pack of identical epsim.battery_cell cells.
%   Cells are assumed perfectly balanced, so the pack is the cell model with
%   voltage x Ns and current x Np.
arguments
    Ns (1,1) double {mustBePositive, mustBeInteger} = 4
    Np (1,1) double {mustBePositive, mustBeInteger} = 3
    opts.C_rate_charge (1,1) double = 0.5   % CC charge limit (C)
end
pk.cell = epsim.battery_cell();
pk.Ns = Ns; pk.Np = Np;
pk.Q_Ah = Np*pk.cell.Q_Ah;
pk.I_cc = opts.C_rate_charge*pk.Q_Ah;       % A, CC limit (pack)
pk.V_cv = Ns*pk.cell.V_cv;
pk.V_min = Ns*pk.cell.V_min;
% Stored chemical energy from SOC 0 -> 1 at OCV (Wh), for energy-balance checks
s = linspace(0, 1, 2001);
pk.E_full_Wh = Ns*pk.Q_Ah*trapz(s, pk.cell.ocv(s));
pk.E_of_soc = @(soc) Ns*pk.Q_Ah*arrayfun(@(x) trapz(linspace(0,x,401), pk.cell.ocv(linspace(0,x,401))), soc);
end
