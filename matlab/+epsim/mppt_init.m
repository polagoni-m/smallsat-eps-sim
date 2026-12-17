function s = mppt_init(D0)
%MPPT_INIT Initial MPPT controller state.
s.D = D0; s.Vprev = 0; s.Iprev = 0; s.Pprev = 0;
end
