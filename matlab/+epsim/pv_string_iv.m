function [V, I] = pv_string_iv(p, G, T, I)
%PV_STRING_IV I-V curve of a series string with one bypass diode per cell.
%   [V, I] = epsim.pv_string_iv(p, G, T, I) returns string voltage V for each
%   string current I (column vector). G is a vector of per-cell irradiance
%   (W/m^2), one entry per cell; T is the common cell temperature (K).
%   Each cell has an antiparallel bypass diode (epsim.bypass_diode), so the
%   current through the cell/diode pair is I_cell(Vc) + I_bd(Vc), where
%   I_bd = IS*(exp(-Vc/(N*Vt)) - 1). Each Vc is found by bisection
%   (the pair current is monotonically decreasing in Vc).
c = epsim.constants();
d = epsim.bypass_diode();
Vt = c.k*T/c.q;
I = I(:);
V = zeros(size(I));
for k = 1:numel(G)
    q = epsim.pv_cell_at(p, G(k), T);
    lo = -1.5*ones(size(I)); hi = 4.5*ones(size(I));
    for it = 1:70
        mid = 0.5*(lo + hi);
        g = epsim.pv_cell_current(mid, q) + d.IS*(exp(-mid/(d.N*Vt)) - 1) - I;
        pos = g > 0;          % pair current too high -> raise voltage
        lo(pos) = mid(pos);
        hi(~pos) = mid(~pos);
    end
    V = V + 0.5*(lo + hi);
end
end
