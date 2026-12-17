classdef MPPTTest < matlab.unittest.TestCase
    %MPPTTEST Both algorithms on a static curve with a quasi-static buck (Vpv = Vbat/D).
    properties
        p
    end
    methods (TestClassSetup)
        function setup(tc)
            addpath(fullfile(fileparts(fileparts(mfilename("fullpath")))));
            tc.p = epsim.fit_single_diode(epsim.cell_datasheet());
        end
    end
    methods (Test, ParameterCombination = "exhaustive")
        function convergesToMpp(tc, alg, condition)
            G = condition(1); T = condition(2) + 273.15;
            q = epsim.pv_cell_at(tc.p, G, T); Ns = 10; Np = 2; Vbat = 15;
            Pm = epsim.pv_mpp(q, Ns, Np);
            prm = epsim.mppt_defaults(); s = epsim.mppt_init(0.9);
            P = zeros(400, 1);
            for k = 1:400
                V = Vbat/s.D; I = Np*epsim.pv_cell_current(V/Ns, q);
                P(k) = V*I;
                [~, s] = epsim.mppt_step(alg, V, I, s, prm);
            end
            tc.verifyGreaterThan(mean(P(end-100:end))/Pm, 0.99);
        end
    end
    methods (Test)
        function dutyStaysInLimits(tc)
            prm = epsim.mppt_defaults(); s = epsim.mppt_init(0.5);
            for k = 1:1000
                [D, s] = epsim.mppt_step(1, 10 + rand, 1 + rand, s, prm);
                tc.assertGreaterThanOrEqual(D, prm.D_min); tc.assertLessThanOrEqual(D, prm.D_max);
            end
        end
        function darkArrayParksDuty(tc)
            prm = epsim.mppt_defaults();
            [D] = epsim.mppt_step(2, 20, 0.001, epsim.mppt_init(0.8), prm);
            tc.verifyEqual(D, prm.D_wake);
        end
    end
    properties (TestParameter)
        alg = {1, 2, 3}
        condition = {[1361 30], [1361 -60], [600 60]}
    end
end
