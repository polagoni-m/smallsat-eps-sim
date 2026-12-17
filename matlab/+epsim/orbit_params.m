function o = orbit_params(h, beta_deg)
%ORBIT_PARAMS Circular-orbit period and cylindrical-shadow eclipse fraction.
%   o = epsim.orbit_params(h, beta_deg) for altitude h (m) and solar beta angle
%   beta_deg (deg, angle between the Sun vector and the orbit plane).
%
%   Period (Kepler):  T = 2*pi*sqrt(r^3/mu),  r = R_E + h
%   Eclipse fraction (cylindrical Earth shadow, e.g. Wertz & Larson,
%   Space Mission Analysis and Design, 3rd ed., Sec. 5.1):
%       f_E = (1/pi) * acos( sqrt(h^2 + 2*R_E*h) / (r*cos(beta)) )
%   valid while |beta| < beta* = asin(R_E/r); above beta* there is no eclipse.
c = epsim.constants();
o.h = h;
o.beta = deg2rad(beta_deg);
o.r = c.R_E + h;
o.T = 2*pi*sqrt(o.r^3/c.mu_E);
o.n = 2*pi/o.T;
o.beta_star = asin(c.R_E/o.r);
if abs(o.beta) < o.beta_star
    o.eclipse_fraction = acos(sqrt(h^2 + 2*c.R_E*h)/(o.r*cos(o.beta)))/pi;
else
    o.eclipse_fraction = 0;
end
o.T_eclipse = o.eclipse_fraction*o.T;
o.T_sun = o.T - o.T_eclipse;
end
