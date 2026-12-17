classdef BatteryTest < matlab.unittest.TestCase
    %BATTERYTEST 2RC cell model, coulomb counting and CC-CV charge control.
    methods (TestClassSetup)
        function setup(~)
            addpath(fullfile(fileparts(fileparts(mfilename("fullpath")))));
        end
    end
    methods (Test)
        function ocvEndpointsFromPaper(tc)
            b = epsim.battery_cell();
            tc.verifyEqual(b.ocv(1), -1.031*exp(-35) + 3.685 + 0.2156 - 0.1178 + 0.3201, "AbsTol", 1e-12);
            tc.verifyGreaterThan(b.ocv(1), b.V_cv);           % CV at 4.1 V stops just below full
            s = linspace(0, 1, 200); tc.verifyTrue(all(diff(b.ocv(s)) > 0));
        end
        function coulombCountingIsExact(tc)
            pk = epsim.battery_pack(4, 3);
            st = struct("soc", 0.9, "v1", 0, "v2", 0);
            n = 600; dt = 1; Iacc = 0;
            for k = 1:n
                [st, ~, I] = epsim.battery_step(st, 20, dt, pk);
                Iacc = Iacc + I*dt;
            end
            tc.verifyEqual(0.9 - st.soc, Iacc/(3600*pk.Q_Ah), "AbsTol", 1e-12);
        end
        function dischargeDeliversRequestedPower(tc)
            pk = epsim.battery_pack(4, 3);
            st = struct("soc", 0.8, "v1", 0, "v2", 0);
            [~, Vt, I] = epsim.battery_step(st, 25, 1, pk);
            tc.verifyEqual(Vt*I, 25, "RelTol", 1e-10);
        end
        function chargeCurrentLimited(tc)
            pk = epsim.battery_pack(4, 3);
            st = struct("soc", 0.3, "v1", 0, "v2", 0);
            [st, ~, I] = epsim.battery_step(st, -200, 1, pk);
            tc.verifyEqual(I, -pk.I_cc, "AbsTol", 1e-12);
            tc.verifyTrue(st.clipped);
        end
        function constantVoltageNeverExceeded(tc)
            pk = epsim.battery_pack(4, 3);
            st = struct("soc", 0.97, "v1", 0, "v2", 0); Vmax = 0;
            for k = 1:3600
                [st, Vt] = epsim.battery_step(st, -40, 1, pk);
                Vmax = max(Vmax, Vt);
            end
            tc.verifyLessThanOrEqual(Vmax, pk.V_cv + 1e-9);
            tc.verifyLessThan(st.soc, 1);
        end
        function rcRelaxesAfterLoad(tc)
            pk = epsim.battery_pack(4, 3);
            st = struct("soc", 0.7, "v1", 0, "v2", 0);
            for k = 1:300, st = epsim.battery_step(st, 30, 1, pk); end
            v_load = st.v1 + st.v2;
            for k = 1:3000, st = epsim.battery_step(st, 0, 1, pk); end
            tc.verifyLessThan(st.v1 + st.v2, 0.05*v_load);
        end
    end
end
