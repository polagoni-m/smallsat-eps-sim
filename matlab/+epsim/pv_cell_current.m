function I = pv_cell_current(V, q)
%PV_CELL_CURRENT Cell current I(V) for translated parameters q (from epsim.pv_cell_at).
%   Solves I = Iph - I0*(exp((V+I*Rs)/a) - 1) - (V+I*Rs)/Rsh with Newton's
%   method, vectorised over V. f(I) is decreasing and concave in I, so
%   Newton started to the right of the root converges monotonically.
I = q.Iph + abs(V)/q.Rsh + 0.01 + zeros(size(V));
for it = 1:200
    x = (V + I*q.Rs)/q.a;
    e = exp(x);
    f = q.Iph - q.I0*(e - 1) - (V + I*q.Rs)/q.Rsh - I;
    df = -q.I0*e*q.Rs/q.a - q.Rs/q.Rsh - 1;
    dI = f./df;
    I = I - dI;
    if max(abs(dI(:))) < 1e-13
        break
    end
end
end
