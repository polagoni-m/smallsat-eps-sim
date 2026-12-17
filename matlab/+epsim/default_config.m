function cfg = default_config()
%DEFAULT_CONFIG Baseline mission/EPS configuration (all values are assumptions
%   except where a datasheet is cited in the called functions).
cfg.h = 500e3;            % m, circular LEO altitude
cfg.beta_deg = 0;         % deg, worst case (longest eclipse)
cfg.dt = 1;               % s
cfg.thermal_warmup = 4;   % orbits of thermal warm-up before the kept orbit
cfg.N_orbits = 15;        % ~1 day
cfg.Ns = 10;              % cells per string
cfg.Np = 2;               % strings in parallel
cfg.eta_track = 0.99;     % MPPT tracking efficiency (overwritten by the MPPT study result)
cfg.eta_mppt = 0.95;      % assumed MPPT buck converter efficiency
cfg.eta_pol  = 0.90;      % assumed point-of-load regulator efficiency
cfg.batt_Ns = 4;          % 4S -> 12.0 .. 16.4 V battery-dominated bus
cfg.batt_Np = 3;          % 3P of 0.85 Ah cells -> 2.55 Ah
cfg.soc0 = 0.95;          % initial state of charge (OCV below the 4.1 V/cell CV limit)
cfg.bus_min = 12.0;       % V, bus regulation window low (4 x 3.0 V)
cfg.bus_max = 16.4;       % V, bus regulation window high (4 x 4.1 V CV)
cfg.condition = "BOL";
end
