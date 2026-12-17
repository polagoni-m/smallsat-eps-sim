function s = mppt_init(D0)
%MPPT_INIT Initial MPPT controller state.
s.D = D0; s.Vprev = 0; s.Iprev = 0; s.Pprev = 0;
s.idle = 0;     % consecutive steps without a duty change
s.dir = 1;      % sign of the last duty change
end
