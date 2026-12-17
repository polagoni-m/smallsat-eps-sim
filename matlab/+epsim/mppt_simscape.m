function R = mppt_simscape(env, p, cfg, algs, opts)
%MPPT_SIMSCAPE Run the average-model MPPT converter over one orbit for each algorithm.
%   env: epsim.orbit_environment output (one orbit, t = 0 at orbit noon)
%   The run starts at mid-eclipse so eclipse exit, the full sunlit arc and
%   eclipse entry are all inside one simulation.
arguments
    env struct
    p struct
    cfg struct
    algs (1,:) double = [1 2]
    opts.modelDir = tempdir
    opts.Ts_mppt (1,1) double = 0.1
    opts.Vbat (1,1) double = 15.0
    opts.L_H (1,1) double = 47e-6
    opts.RL (1,1) double = 0.03
    opts.Cin (1,1) double = 220e-6
    opts.span (1,1) double = NaN
    opts.Vf_block (1,1) double = 0.3
end
mdl = epsim.build_mppt_model(opts.modelDir);
o = env.o;
% shift so that t = 0 is mid-eclipse
tt = env.t; sh = o.T/2;
ts = mod(tt - sh, o.T); [ts, ix] = sort(ts);
Gs = env.G(ix); Tsh = env.T(ix);
span = opts.span; if isnan(span), span = ts(end); end
Gin = [ts Gs]; Tin = [ts Tsh];
for k = numel(algs):-1:1
    si(k) = Simulink.SimulationInput(mdl);
    si(k) = si(k).setVariable("Gin", Gin).setVariable("Tin", Tin).setVariable("alg", algs(k)) ...
        .setVariable("Ts_mppt", opts.Ts_mppt).setVariable("Vbat", opts.Vbat) ...
        .setVariable("Vf_block", opts.Vf_block).setVariable("D_wake", epsim.mppt_defaults().D_wake) ...
        .setVariable("L_H", opts.L_H).setVariable("RL", opts.RL).setVariable("Cin", opts.Cin) ...
        .setVariable("a_Iph", p.Iph).setVariable("a_I0", p.I0).setVariable("a_n", p.n) ...
        .setVariable("a_Rs", p.Rs).setVariable("a_Rsh", p.Rsh).setVariable("a_Gref", p.G_ref) ...
        .setVariable("a_Tref", p.T_ref).setVariable("a_XTI", p.XTI).setVariable("a_EG", p.EG) ...
        .setVariable("a_TIPH1", p.TIPH1).setVariable("a_Ns", cfg.Ns).setVariable("a_Np", cfg.Np) ...
        .setModelParameter("StopTime", num2str(span));
end
out = sim(si, "ShowProgress", "off");
R = struct([]);
for k = 1:numel(algs)
    if ~isempty(out(k).ErrorMessage), error("epsim:mppt_simscape:sim", "%s", out(k).ErrorMessage); end
    t = (0:numel(out(k).Vlog) - 1)'*opts.Ts_mppt;
    R(k).alg = algs(k);
    R(k).t = t;
    R(k).V = out(k).Vlog(:); R(k).I = out(k).Ilog(:); R(k).D = out(k).Dlog(:);
    R(k).E = out(k).Elog(:);                                  % J, integral of Vpv*Ipv
    R(k).G = interp1(ts, Gs, t); R(k).T = interp1(ts, Tsh, t);
    R(k).Pmp = cfg.Ns*cfg.Np*env.tbl.P_at(R(k).G, R(k).T);    % available maximum power
    R(k).ts = ts; R(k).Gs = Gs; R(k).Ts = Tsh; R(k).o = o;
end
close_system(mdl, 0);
end
