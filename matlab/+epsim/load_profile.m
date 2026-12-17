function [P, per_load] = load_profile(t, in_eclipse, o, L)
%LOAD_PROFILE Instantaneous load power (W) at regulator inputs on time grid t.
%   in_eclipse is a logical vector (shadow function < 0.5) on the same grid.
%   o is the orbit struct; L the table from epsim.load_table.
t = t(:); in_eclipse = in_eclipse(:);
per_load = zeros(numel(t), height(L));
tau = mod(t, o.T);                         % time since orbit noon
ecl_entry = (o.T - o.T_eclipse)/2;         % eclipse is centred on T/2
for k = 1:height(L)
    switch L.mode(k)
        case "always"
            on = true(size(t));
        case "pulse"
            on = mod(t, L.period_s(k)) < L.on_s(k);
        case "eclipse"
            on = in_eclipse & (mod(t, L.period_s(k)) < L.on_s(k));
        case "window"
            switch L.start(k)
                case "ecl_entry"
                    t0 = ecl_entry;
                case "noon_centred"
                    t0 = mod(-L.on_s(k)/2, o.T);
                otherwise
                    error("epsim:load_profile:start", "Unknown window start %s", L.start(k));
            end
            on = mod(tau - t0, o.T) < L.on_s(k);
        otherwise
            error("epsim:load_profile:mode", "Unknown mode %s", L.mode(k));
    end
    per_load(:, k) = L.P_W(k)*on;
end
P = sum(per_load, 2);
end
