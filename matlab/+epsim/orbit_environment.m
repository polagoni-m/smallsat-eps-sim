function env = orbit_environment(cfg, p)
%ORBIT_ENVIRONMENT Irradiance, shadow and array temperature over one orbit.
%   Runs the one-node thermal model for cfg.thermal_warmup orbits and keeps
%   the last one, so the returned profile is periodic.
%   cfg fields: h, beta_deg, dt, Ns, Np, thermal_warmup.
c = epsim.constants();
o = epsim.orbit_params(cfg.h, cfg.beta_deg);
ds_area = epsim.cell_datasheet().area_glass;
nw = cfg.thermal_warmup;
t = (0:cfg.dt:nw*o.T)';
nu = epsim.shadow_function(t, o);
G = c.S0*nu;                                 % sun-pointed array: no cosine loss
tbl = epsim.pmp_table(p);
th = epsim.thermal_defaults();
% thermal model and electrical extraction are coupled: iterate twice
Pa = zeros(size(t));
for it = 1:3
    T = epsim.array_thermal(t, G, Pa, th);
    Pa = tbl.P_at(G, T)/ds_area;               % W/m^2 extracted at MPP
end
keep = t >= (nw - 1)*o.T - 1e-9;
env.o = o;
env.t = t(keep) - t(find(keep, 1));
env.nu = nu(keep);
env.G = G(keep);
env.T = T(keep);
env.Pmp_cell = tbl.P_at(env.G, env.T);
env.Vmp_cell = tbl.V_at(env.G, env.T);
env.tbl = tbl;
end
