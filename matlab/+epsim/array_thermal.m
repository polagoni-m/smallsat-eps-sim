function T = array_thermal(t, G, P_elec_per_area, th)
%ARRAY_THERMAL One-node areal energy balance for a sun-pointed deployable panel.
%   T = epsim.array_thermal(t, G, P_elec_per_area, th) integrates
%       C_a dT/dt = alpha*G - P_elec/A + eps_b*F_back*q_IR
%                   - (eps_f + eps_b)*sigma*T^4
%   with forward Euler on the time grid t (s). G is the irradiance on the
%   front face (W/m^2) and P_elec_per_area the electrical power extracted
%   (W/m^2). Parameters in struct th (see epsim.thermal_defaults). This is a
%   deliberately simple prescribed-environment model: no albedo, no
%   conduction to the bus, no Earth-IR on the front face.
c = epsim.constants();
T = zeros(size(t));
T(1) = th.T0;
for k = 2:numel(t)
    dt = t(k) - t(k-1);
    q_in = th.alpha*G(k-1) - P_elec_per_area(k-1) + th.eps_b*th.F_back*th.q_IR;
    q_out = (th.eps_f + th.eps_b)*c.sigma*T(k-1)^4;
    T(k) = T(k-1) + dt*(q_in - q_out)/th.C_a;
end
end
