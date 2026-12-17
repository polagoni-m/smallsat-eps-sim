function q = pv_cell_at(p, G, T)
%PV_CELL_AT Single-diode parameters translated to irradiance G (W/m^2) and temperature T (K).
%   q = epsim.pv_cell_at(p, G, T) returns a struct with fields Iph, I0, a (= n*Vt),
%   Rs, Rsh. Uses the SPICE / Simscape temperature law documented in
%   epsim.fit_single_diode. G and T must be scalars.
c = epsim.constants();
Vt = c.k*T/c.q;
q.Iph = p.Iph*(G/p.G_ref)*(1 + p.TIPH1*(T - p.T_ref));
q.I0  = p.I0*(T/p.T_ref)^(p.XTI/p.n)*exp((T/p.T_ref - 1)*p.EG/(p.n*Vt));
q.a   = p.n*Vt;
q.Rs  = p.Rs;
q.Rsh = p.Rsh;
end
