function tbl = pmp_table(p)
%PMP_TABLE Cell maximum power on a (G, T) grid for fast interpolation.
Gv = [0 1 5 10 25 50 100:100:1500];
Tv = (140:5:420)';                         % K
P = zeros(numel(Tv), numel(Gv)); V = P;
for i = 1:numel(Tv)
    for j = 1:numel(Gv)
        if Gv(j) > 0
            [P(i,j), V(i,j)] = epsim.pv_mpp(epsim.pv_cell_at(p, Gv(j), Tv(i)));
        end
    end
end
tbl.G = Gv; tbl.T = Tv; tbl.P = P; tbl.V = V;
tbl.P_at = @(G, T) interp2(Gv, Tv, P, min(max(G,0),1500), min(max(T,140),420), "linear");
tbl.V_at = @(G, T) interp2(Gv, Tv, V, min(max(G,0),1500), min(max(T,140),420), "linear");
end
