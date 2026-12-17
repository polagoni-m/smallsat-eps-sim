function L = load_table()
%LOAD_TABLE Assumed load list for a representative small-satellite bus.
%   These are design INPUTS (assumptions), not results. Powers are at the
%   input of each load's point-of-load regulator.
%   mode:
%     "always"  - continuous
%     "pulse"   - on for on_s seconds out of every period_s seconds
%     "window"  - on during [start_frac, start_frac + dur_s/T) of each orbit,
%                 start_frac measured from orbit noon (0) ... eclipse centre 0.5
%     "eclipse" - pulse duty applied only while in eclipse (thermostat proxy)
%   start "ecl_entry" places a window at eclipse entry (worst case).
name   = ["OBC"; "EPS controller + telemetry"; "GNSS receiver"; "ADCS (wheels + sensors)"; ...
          "UHF receiver"; "UHF beacon TX"; "S-band downlink TX"; "Payload imager"; "Battery heater"];
P_W    = [1.5; 0.8; 1.0; 4.5; 0.5; 4.0; 20.0; 30.0; 3.0];
mode   = ["always"; "always"; "always"; "always"; "always"; "pulse"; "window"; "window"; "eclipse"];
on_s   = [NaN; NaN; NaN; NaN; NaN; 10; 600; 900; 60];
period_s = [NaN; NaN; NaN; NaN; NaN; 100; NaN; NaN; 100];
start  = ["";"";"";"";"";""; "ecl_entry"; "noon_centred"; ""];
L = table(name, P_W, mode, on_s, period_s, start);
end
