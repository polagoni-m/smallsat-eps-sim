function [st, Vt, I] = battery_step(st, P, dt, pk)
%BATTERY_STEP Advance the pack one step for a requested terminal power.
%   [st, Vt, I] = epsim.battery_step(st, P, dt, pk)
%   P  > 0 : discharge power demanded from the battery (W)
%   P  < 0 : charge power offered to the battery (W)
%   st fields: soc, v1, v2 (per-cell RC voltages), clipped (charge limited).
%   Pack current I > 0 is discharge. Terminal voltage per cell:
%       v = OCV(soc) - v1 - v2 - i*R0,   i = I/Np
%   Charge control is CC-CV: |I| <= I_cc and Vt <= V_cv. If either limit is
%   active the accepted charge power is lower than offered (st.clipped = true)
%   and the MPPT converter is assumed to back off the array.
%   RC states use the exact zero-order-hold update; SOC uses coulomb counting.
c = pk.cell; Ns = pk.Ns; Np = pk.Np;
s = min(max(st.soc, 0), 1);
R0 = c.R0(s)*Ns/Np;                 % pack-level series resistance
X = Ns*(c.ocv(s) - st.v1 - st.v2);  % pack voltage behind R0
disc = X^2 - 4*R0*P;
st.brownout = disc < 0;
if st.brownout
    I = X/(2*R0);                    % maximum-power point of the source
else
    I = (X - sqrt(disc))/(2*R0);
end
st.clipped = false;
if I < 0
    I_cv = (X - pk.V_cv)/R0;         % current that puts Vt exactly at V_cv
    I_lim = max(-pk.I_cc, I_cv);
    if I < I_lim
        I = min(I_lim, 0);
        st.clipped = true;
    end
end
Vt = X - I*R0;
i = I/Np;                            % per-cell current
a1 = exp(-dt/(c.R1(s)*c.C1(s)));
a2 = exp(-dt/(c.R2(s)*c.C2(s)));
st.v1 = a1*st.v1 + (1 - a1)*c.R1(s)*i;
st.v2 = a2*st.v2 + (1 - a2)*c.R2(s)*i;
st.soc = st.soc - I*dt/(3600*pk.Q_Ah);
end
