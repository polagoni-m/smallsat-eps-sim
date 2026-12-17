function c = constants()
%CONSTANTS Physical and astronomical constants used across the package (SI).
c.q     = 1.602176634e-19;   % C, elementary charge (CODATA 2018, exact)
c.k     = 1.380649e-23;      % J/K, Boltzmann constant (CODATA 2018, exact)
c.sigma = 5.670374419e-8;    % W/(m^2 K^4), Stefan-Boltzmann constant
c.mu_E  = 3.986004418e14;    % m^3/s^2, Earth gravitational parameter (WGS-84)
c.R_E   = 6378.137e3;        % m, Earth equatorial radius (WGS-84)
c.R_S   = 6.957e8;           % m, nominal solar radius (IAU 2015 B3)
c.AU    = 1.495978707e11;    % m, astronomical unit (IAU 2012)
c.S0    = 1361;              % W/m^2, total solar irradiance at 1 AU (Kopp & Lean 2011)
end
