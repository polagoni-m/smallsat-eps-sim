function r = run_power_budget(cfg)
%RUN_POWER_BUDGET Orbit-by-orbit power balance with array, MPPT, battery and loads.
%   r = epsim.run_power_budget(cfg) simulates cfg.N_orbits orbits at step cfg.dt.
%   Topology: solar array -> MPPT buck (eta_mppt) -> battery-dominated bus
%   (bus voltage = battery terminal voltage) -> point-of-load regulators
%   (eta_pol) -> loads. The battery absorbs the difference under CC-CV
%   control; when charge is limited the array is curtailed (operated off MPP).
if nargin < 1, cfg = epsim.default_config(); end
ds = epsim.cell_datasheet(cfg.condition);
p = epsim.fit_single_diode(ds);
env = epsim.orbit_environment(cfg, p);
o = env.o;
pk = epsim.battery_pack(cfg.batt_Ns, cfg.batt_Np);

n_orb = numel(env.t);
t = (0:cfg.dt:cfg.N_orbits*o.T - cfg.dt)';
idx = mod(round(t/cfg.dt), n_orb - 1) + 1;   % periodic environment
G = env.G(idx); Tarr = env.T(idx); nu = env.nu(idx);
P_avail = cfg.Ns*cfg.Np*env.Pmp_cell(idx)*cfg.eta_track*cfg.eta_mppt;   % at bus
in_ecl = nu < 0.5;
L = epsim.load_table();
[P_load, per_load] = epsim.load_profile(t, in_ecl, o, L);
P_load_bus = P_load/cfg.eta_pol;

N = numel(t);
soc = zeros(N,1); Vbus = soc; Ibat = soc; P_arr = soc; clipped = false(N,1); brown = clipped;
v1 = soc; v2 = soc;
st.soc = cfg.soc0; st.v1 = 0; st.v2 = 0;
for k = 1:N
    P_net = P_load_bus(k) - P_avail(k);         % >0 battery must supply
    [st, Vt, I] = epsim.battery_step(st, P_net, cfg.dt, pk);
    soc(k) = st.soc; Vbus(k) = Vt; Ibat(k) = I; v1(k) = st.v1; v2(k) = st.v2;
    clipped(k) = st.clipped; brown(k) = st.brownout;
    P_arr(k) = P_load_bus(k) - Vt*I;            % array power actually used at bus
end

r.cfg = cfg; r.p = p; r.env = env; r.o = o; r.pk = pk; r.L = L;
r.t = t; r.G = G; r.Tarr = Tarr; r.nu = nu; r.in_ecl = in_ecl;
r.P_avail = P_avail; r.P_arr = P_arr; r.P_load = P_load; r.P_load_bus = P_load_bus;
r.per_load = per_load;
r.soc = soc; r.Vbus = Vbus; r.Ibat = Ibat; r.clipped = clipped; r.brownout = brown;
r.v1 = v1; r.v2 = v2;

% ---- per-orbit summary --------------------------------------------------
k_orb = floor(t/o.T) + 1;
M = cfg.N_orbits;
[E_av, E_used, E_ld, smin, send, vmin, vmax] = deal(zeros(M,1));
for m = 1:M
    s = k_orb == m;
    E_av(m) = sum(P_avail(s))*cfg.dt/3600;
    E_used(m) = sum(P_arr(s))*cfg.dt/3600;
    E_ld(m) = sum(P_load_bus(s))*cfg.dt/3600;
    smin(m) = min(soc(s));
    send(m) = soc(find(s, 1, "last"));
    vmin(m) = min(Vbus(s));
    vmax(m) = max(Vbus(s));
end
S = table((1:M)', E_av, E_used, E_ld, smin, send, 1 - smin, vmin, vmax, ...
    'VariableNames', ["orbit", "E_avail_Wh", "E_array_used_Wh", "E_load_bus_Wh", ...
    "soc_min", "soc_end", "DoD_max", "Vbus_min", "Vbus_max"]);
r.per_orbit = S;

% ---- energy balance check ---------------------------------------------------
% array-in - load = energy into battery terminals = chemical storage + losses
E_term = -sum(Vbus.*Ibat)*cfg.dt/3600;                    % Wh into terminals
ocv_pack = pk.Ns*pk.cell.ocv(min(max(soc,0),1));
E_chem = -sum(ocv_pack.*Ibat)*cfg.dt/3600;                % Wh at OCV (coulomb x OCV)
E_loss = sum((ocv_pack - Vbus).*Ibat)*cfg.dt/3600;        % dissipated in R0, R1, R2 (>= 0)
E_stored_delta = pk.E_of_soc(soc(end)) - pk.E_of_soc(cfg.soc0);
r.balance.E_array_Wh = sum(P_arr)*cfg.dt/3600;
r.balance.E_load_bus_Wh = sum(P_load_bus)*cfg.dt/3600;
r.balance.E_terminal_Wh = E_term;
r.balance.E_chem_Wh = E_chem;
r.balance.E_loss_Wh = E_loss;
r.balance.terminal_split_Wh = E_term - E_chem - E_loss;   % identity, ~0
r.balance.E_stored_delta_Wh = E_stored_delta;
r.balance.closure_Wh = r.balance.E_array_Wh - r.balance.E_load_bus_Wh - E_term;
r.balance.storage_closure_Wh = E_chem - E_stored_delta;
end
