function G = pol_plant(pp, Vin, Rload)
%POL_PLANT Control-to-output transfer function vout/d of the average buck model.
%   States x = [iL; vC]:
%     L diL/dt = d*Vin - RL*iL - vout
%     C dvC/dt = iL - vout/Rload
%     vout = (Rload*(vC + Resr*iL))/(Rload + Resr)   (ESR in series with C)
%   Returns a Control System Toolbox ss model with input d and output vout.
R = Rload; Rc = pp.Resr; k = R/(R + Rc);
A = [-(pp.RL + k*Rc)/pp.L, -k/pp.L;
      k/pp.C,              -1/((R + Rc)*pp.C)];
B = [Vin/pp.L; 0];
Cm = [k*Rc, k];
G = ss(A, B, Cm, 0);
end
