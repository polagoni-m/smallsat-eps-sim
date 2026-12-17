function [Pmp, Vmp, Imp] = pv_mpp(q, Ns, Np)
%PV_MPP Maximum power point of an Ns x Np array of identical cells (no mismatch).
%   q is a translated cell struct from epsim.pv_cell_at.
if nargin < 2, Ns = 1; end
if nargin < 3, Np = 1; end
if q.Iph <= 0
    Pmp = 0; Vmp = 0; Imp = 0; return
end
voc = fzero(@(V) epsim.pv_cell_current(V, q), [0 8]);
negP = @(V) -V*epsim.pv_cell_current(V, q);
Vc = fminbnd(negP, 0.5*voc, voc, optimset("TolX", 1e-9));
Ic = epsim.pv_cell_current(Vc, q);
Vmp = Ns*Vc; Imp = Np*Ic; Pmp = Vmp*Imp;
end
