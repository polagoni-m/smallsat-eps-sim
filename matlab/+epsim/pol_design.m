function d = pol_design(pp)
%POL_DESIGN Voltage-mode PID (filtered derivative) design for the POL buck.
%   A plain PI cannot add the phase lead needed above the LC resonance
%   (f0 = 1/(2*pi*sqrt(L*C)) ~ 5 kHz), so a PIDF is tuned with pidtune for
%   the target crossover pp.f_c and a 60 deg phase-margin goal.
Rload = pp.Vref/pp.I_lo;
G = epsim.pol_plant(pp, pp.Vin_design, Rload);
H = tf(1, [pp.tau_s 1]);
C = pidtune(G*H, "PIDF", 2*pi*pp.f_c, pidtuneOptions("PhaseMargin", 60));
[Gm, Pm, ~, Wcp] = margin(C*G*H);
d.Kp = C.Kp; d.Ki = C.Ki; d.Kd = C.Kd; d.Tf = C.Tf;
d.PM_deg = Pm; d.GM_dB = 20*log10(Gm); d.fc_Hz = Wcp/(2*pi);
% same margins at the lowest bus voltage
[Gm2, Pm2, ~, Wcp2] = margin(C*epsim.pol_plant(pp, 12.0, Rload)*H);
d.PM12_deg = Pm2; d.GM12_dB = 20*log10(Gm2); d.fc12_Hz = Wcp2/(2*pi);
d.G = G; d.H = H; d.C = C;
end
