classdef POLTest < matlab.unittest.TestCase
    %POLTEST 5 V point-of-load loop design and Simscape load-step check.
    methods (TestClassSetup)
        function setup(~)
            addpath(fullfile(fileparts(fileparts(mfilename("fullpath")))));
            epsim.guard_path();
        end
    end
    methods (Test)
        function plantDcGain(tc)
            pp = epsim.pol_params(); R = 5;
            G = epsim.pol_plant(pp, 16.4, R);
            tc.verifyEqual(dcgain(G), 16.4*R/(R + pp.RL), "RelTol", 1e-9);
        end
        function loopHasMargin(tc)
            d = epsim.pol_design(epsim.pol_params());
            tc.verifyGreaterThan(d.PM_deg, 45);
            tc.verifyGreaterThan(d.PM12_deg, 45);
        end
        function loadStepSettles(tc)
            tc.assumeTrue(license("test", "Simscape") == 1);
            pp = epsim.pol_params(); d = epsim.pol_design(pp);
            T = epsim.pol_simscape(pp, d, [12.0 16.4], tempdir);
            tc.verifyLessThan(abs(T.err_hi_mV), 5);
            tc.verifyLessThan(T.settle_step_us, 500);
            tc.verifyLessThan(T.undershoot_mV, 0.1*pp.Vref*1e3);   % within a 10 % transient window
        end
    end
end
