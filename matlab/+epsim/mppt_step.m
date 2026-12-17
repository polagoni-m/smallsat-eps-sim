function [D, s] = mppt_step(alg, V, I, s, prm)
%MPPT_STEP One update of a duty-cycle MPPT on a buck stage (Vpv = Vbat/D).
%   alg = 1 : perturb and observe (P&O)
%   alg = 2 : incremental conductance (IncCond)
%   Raising the PV voltage means lowering D. Both algorithms use the same
%   fixed step prm.dD. While the array is dark (P < prm.P_dark) the duty is
%   parked at prm.D_wake so that tracking restarts near open circuit.
%#codegen
P = V*I;
dV = V - s.Vprev;
dI = I - s.Iprev;
dP = P - s.Pprev;
D = s.D;
if P < prm.P_dark
    D = prm.D_wake;
elseif alg == 1
    % P&O: keep moving the voltage the same way while power rises
    if dP ~= 0
        if (dP > 0) == (dV > 0)
            D = D - prm.dD;      % raise V
        else
            D = D + prm.dD;      % lower V
        end
    end
else
    % IncCond: at the MPP dI/dV = -I/V
    if abs(dV) < prm.eps_v
        if abs(dI) >= prm.eps_i
            if dI > 0
                D = D - prm.dD;
            else
                D = D + prm.dD;
            end
        end
    else
        g = dI/dV + I/V;
        if g > prm.eps_g
            D = D - prm.dD;      % left of MPP: raise V
        elseif g < -prm.eps_g
            D = D + prm.dD;      % right of MPP: lower V
        end
    end
end
D = min(max(D, prm.D_min), prm.D_max);
s.D = D; s.Vprev = V; s.Iprev = I; s.Pprev = P;
end
