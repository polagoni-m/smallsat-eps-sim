function prm = mppt_defaults()
%MPPT_DEFAULTS Tuning shared by both MPPT algorithms (assumed values).
prm.dD    = 0.004;   % duty-cycle perturbation per MPPT step
prm.D_min = 0.30;    % duty limits of the buck stage (Vpv = Vbat/D)
prm.D_max = 0.98;
prm.D_wake = 0.60;   % duty applied while the array is dark (Vpv ~ 25 V on restart)
prm.P_dark = 0.5;    % W, below this the array is treated as dark
prm.eps_g = 1e-3;    % 1/ohm, IncCond dead band on dI/dV + I/V
prm.eps_v = 1e-4;    % V, IncCond "no voltage change" threshold
prm.eps_i = 1e-4;    % A, IncCond "no current change" threshold
prm.n_idle = 10;     % IncCond-reprobe: idle steps before a forced probe (1 s at 10 Hz)
end
