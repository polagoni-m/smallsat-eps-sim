function pp = pol_params()
%POL_PARAMS Assumed 5 V point-of-load buck regulator (fed from the battery bus).
pp.Vref = 5.0;        % V
pp.L = 10e-6;         % H
pp.RL = 0.02;         % ohm, inductor DCR
pp.C = 100e-6;        % F, output capacitance
pp.Resr = 0.01;       % ohm, capacitor ESR
pp.I_lo = 1.0;        % A, load before the step
pp.I_hi = 3.0;        % A, load after the step
pp.tau_s = 1/(2*pi*200e3);   % s, sensing / modulator lag (first order)
pp.f_c = 10e3;        % Hz, target loop crossover for pidtune
pp.Vin_design = 16.4; % V, design at highest bus voltage (highest loop gain)
pp.D_max = 0.95;
end
