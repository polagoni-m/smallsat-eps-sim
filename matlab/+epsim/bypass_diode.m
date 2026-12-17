function d = bypass_diode()
%BYPASS_DIODE Shockley parameters assumed for the external Si bypass diode.
%   The datasheet only gives a typical forward voltage (Vf = 0.8 V at 620 mA,
%   25 degC). IS and N below are an assumption chosen to give Vf ~ 0.70 V at
%   620 mA, below that typical value. The same values are written to the ngspice
%   include file so both tools use one diode.
d.IS = 1e-12;   % A
d.N  = 1.0;     % emission coefficient
end
