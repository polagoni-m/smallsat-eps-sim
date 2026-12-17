function b = battery_cell()
%BATTERY_CELL Li-ion cell equivalent circuit (2RC) from Chen & Rincon-Mora (2006).
%   M. Chen and G. A. Rincon-Mora, "Accurate electrical battery model capable
%   of predicting runtime and I-V performance," IEEE Trans. Energy Convers.,
%   vol. 21, no. 2, pp. 504-511, Jun. 2006, Eqs. (2)-(7).
%   Cell: 850 mAh TCL PL-383562 polymer Li-ion, parameters extracted from
%   pulse-discharge tests at room temperature (temperature effects not modelled).
%   The paper charged the cells with constant current < 800 mA and 4.1 V
%   constant voltage, which sets the CV limit used here.
b.Q_Ah  = 0.85;                                                    % Ah
b.ocv   = @(s) -1.031*exp(-35*s) + 3.685 + 0.2156*s - 0.1178*s.^2 + 0.3201*s.^3;  % V
b.R0    = @(s) 0.1562*exp(-24.37*s) + 0.07446;                     % ohm
b.R1    = @(s) 0.3208*exp(-29.14*s) + 0.04669;                     % ohm  (short RC)
b.C1    = @(s) -752.9*exp(-13.51*s) + 703.6;                       % F
b.R2    = @(s) 6.603*exp(-155.2*s) + 0.04984;                      % ohm  (long RC)
b.C2    = @(s) -6056*exp(-27.12*s) + 4475;                         % F
b.V_cv  = 4.1;    % V, CV charge voltage used in the paper
b.V_min = 3.0;    % V, end of the paper's discharge curves; used as the low-voltage limit
b.source = "Chen & Rincon-Mora, IEEE Trans. Energy Convers. 21(2), 2006";
end
