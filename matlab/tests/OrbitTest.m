classdef OrbitTest < matlab.unittest.TestCase
    %ORBITTEST Orbit period, eclipse geometry and shadow function.
    methods (TestClassSetup)
        function setup(~)
            addpath(fullfile(fileparts(fileparts(mfilename("fullpath")))));
        end
    end
    methods (Test)
        function periodFollowsKepler(tc)
            o = epsim.orbit_params(500e3, 0);
            c = epsim.constants();
            tc.verifyEqual(o.T, 2*pi*sqrt((c.R_E + 500e3)^3/c.mu_E), "RelTol", 1e-12);
            tc.verifyEqual(o.T/60, 94.6, "AbsTol", 0.1);
        end
        function eclipseFractionAnalyticVsShadowFunction(tc)
            for b = [0 30 60]
                o = epsim.orbit_params(500e3, b);
                t = 0:0.25:o.T; nu = epsim.shadow_function(t, o);
                tc.verifyEqual(mean(nu < 0.5), o.eclipse_fraction, "AbsTol", 1e-3);
            end
        end
        function noEclipseAboveBetaStar(tc)
            o = epsim.orbit_params(500e3, 72);
            tc.verifyEqual(o.eclipse_fraction, 0);
            nu = epsim.shadow_function(0:1:o.T, o);
            tc.verifyEqual(min(nu), 1);
        end
        function shadowFunctionBoundedAndHasPenumbra(tc)
            o = epsim.orbit_params(500e3, 0);
            nu = epsim.shadow_function(0:0.1:o.T, o);
            tc.verifyGreaterThanOrEqual(min(nu), 0); tc.verifyLessThanOrEqual(max(nu), 1);
            pen = sum(nu > 0 & nu < 1)*0.1/2;     % per transition
            tc.verifyGreaterThan(pen, 5); tc.verifyLessThan(pen, 15);
        end
        function eclipseCentredOnHalfPeriod(tc)
            o = epsim.orbit_params(500e3, 0);
            tc.verifyEqual(epsim.shadow_function(o.T/2, o), 0);
            tc.verifyEqual(epsim.shadow_function(0, o), 1);
        end
    end
end
