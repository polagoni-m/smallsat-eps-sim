function p = fit_single_diode(ds, opts)
%FIT_SINGLE_DIODE Fit a single-diode (5-parameter) cell model to datasheet points.
%   p = epsim.fit_single_diode(ds) uses the datasheet struct from
%   epsim.cell_datasheet and returns the cell parameters at the reference
%   condition (G_ref, T_ref):
%       I = Iph - I0*(exp((V + I*Rs)/(n*Vt)) - 1) - (V + I*Rs)/Rsh
%
%   Four unknowns (Iph, I0, n, Rs) are solved from four conditions:
%     1) I(0)   = Isc          (short circuit)
%     2) I(Voc) = 0            (open circuit)
%     3) I(Vmp) = Imp          (maximum power point lies on the curve)
%     4) dP/dV  = 0 at (Vmp, Imp)
%   Rsh is held fixed (opts.Rsh, default 1000 ohm) because the datasheet gives
%   no slope at short circuit. The triple-junction cell is lumped into one
%   diode, so n is an effective (lumped) ideality factor; with the fixed
%   Rsh the 3G30-Advanced fit gives n = 2.10 (BOL) and 2.18 (EOL).
%
%   Temperature behaviour uses the SPICE diode law (also used by the
%   Simscape Solar Cell block and ngspice):
%       I0(T)  = I0*(T/Tref)^(XTI/n) * exp((T/Tref - 1)*EG/(n*Vt(T)))
%       Iph(T) = Iph*(1 + TIPH1*(T - Tref))
%   TIPH1 = (dIsc/dT)/Isc from the datasheet, XTI = 3, and EG is solved so
%   that the model's dVoc/dT over 28..78 degC equals the datasheet value.
arguments
    ds struct
    opts.Rsh (1,1) double = 1000
    opts.XTI (1,1) double = 3
end
c = epsim.constants();
Vt = c.k*ds.T_ref/c.q;
Rsh = opts.Rsh;

    function [Iph, I0] = iph_i0(n, Rs)
        % Conditions 1) and 2) are linear in (Iph, I0): solve them exactly.
        a = n*Vt;
        e1 = exp(ds.Isc*Rs/a);
        e2 = exp(ds.Voc/a);
        I0 = (ds.Isc*(1 + Rs/Rsh) - ds.Voc/Rsh)/(e2 - e1);
        Iph = ds.Voc/Rsh + I0*(e2 - 1);
    end

    function r = residual(x)
        n = x(1); Rs = x(2);
        [Iph, I0] = iph_i0(n, Rs);
        a = n*Vt;
        e = exp((ds.Vmp + ds.Imp*Rs)/a);
        fmp = Iph - I0*(e - 1) - (ds.Vmp + ds.Imp*Rs)/Rsh - ds.Imp;
        g = I0/a*e + 1/Rsh;            % -d(diode+shunt current)/dVd
        dIdV = -g/(1 + Rs*g);
        r = [fmp/ds.Isc; (ds.Imp + ds.Vmp*dIdV)/ds.Isc];
    end

o = optimoptions("fsolve", "Display", "off", "FunctionTolerance", 1e-16, ...
    "StepTolerance", 1e-14, "OptimalityTolerance", 1e-14, "MaxIterations", 5000, ...
    "MaxFunctionEvaluations", 2e4);
best = []; bestnorm = inf;
for n0 = [2.5 3 3.5 4 5]
    for Rs0 = [0.005 0.02 0.05 0.1]
        [x, ~, flag] = fsolve(@residual, [n0 Rs0], o);
        nr = norm(residual(x));
        if flag > 0 && x(1) > 0 && x(2) >= 0 && nr < bestnorm
            best = x; bestnorm = nr;
        end
    end
end
if isempty(best) || bestnorm > 1e-9
    error("epsim:fit_single_diode:noConvergence", "No physical single-diode fit found (residual %g).", bestnorm);
end
x = best;
[Iph, I0] = iph_i0(x(1), x(2));
x = [Iph, log(I0), x(1), x(2)];
p.Iph = x(1); p.I0 = exp(x(2)); p.n = x(3); p.Rs = x(4); p.Rsh = Rsh;
p.G_ref = ds.G_ref; p.T_ref = ds.T_ref;
p.XTI = opts.XTI;
p.TIPH1 = ds.dIsc_dT/ds.Isc;
p.EG = 1.0;   % placeholder, solved next

% Solve EG so that dVoc/dT matches the datasheet over 28 -> 78 degC.
dT = 50;
target = ds.Voc + ds.dVoc_dT*dT;
p.EG = fzero(@(eg) voc_at(setfield(p, "EG", eg), ds.T_ref + dT) - target, [0.5 8]); %#ok<SFLD>
p.residual_norm = bestnorm;
p.source = ds.source;
p.condition = ds.condition;
end

function v = voc_at(p, T)
q = epsim.pv_cell_at(p, p.G_ref, T);
v = fzero(@(V) epsim.pv_cell_current(V, q), [0 6]);
end
