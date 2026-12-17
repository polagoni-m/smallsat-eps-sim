function th = thermal_defaults()
%THERMAL_DEFAULTS Assumed parameters for epsim.array_thermal (NOT from a test).
%   alpha comes from the cell datasheet (coverglass absorptivity <= 0.91);
%   the rest are stated assumptions for a thin deployable panel.
ds = epsim.cell_datasheet();
th.alpha  = ds.absorptivity; % datasheet upper bound
th.eps_f  = 0.85;            % assumed front (coverglass) IR emissivity
th.eps_b  = 0.85;            % assumed back-face emissivity
th.C_a    = 2500;            % J/(m^2 K), assumed areal heat capacity (cells + substrate)
th.q_IR   = 237;             % W/m^2, mean Earth outgoing long-wave flux
th.F_back = 0.3;             % assumed back-face view factor to Earth
th.T0     = 273.15;          % K, initial temperature (transient is discarded)
end
