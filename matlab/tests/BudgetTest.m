classdef BudgetTest < matlab.unittest.TestCase
    %BUDGETTEST Orbit power balance: energy closure, SOC bounds, bus window.
    properties
        r
    end
    methods (TestClassSetup)
        function setup(tc)
            addpath(fullfile(fileparts(fileparts(mfilename("fullpath")))));
            cfg = epsim.default_config(); cfg.N_orbits = 6;
            tc.r = epsim.run_power_budget(cfg);
        end
    end
    methods (Test)
        function busEnergyBalanceCloses(tc)
            b = tc.r.balance;
            tc.verifyEqual(b.E_array_Wh - b.E_load_bus_Wh, b.E_terminal_Wh, "AbsTol", 1e-6);
            tc.verifyEqual(b.terminal_split_Wh, 0, "AbsTol", 1e-6);
        end
        function storedEnergyMatchesCoulombCount(tc)
            b = tc.r.balance;
            tc.verifyEqual(b.E_chem_Wh, b.E_stored_delta_Wh, "AbsTol", 0.02*max(1, abs(b.E_chem_Wh)));
        end
        function batteryLossesArePositive(tc)
            tc.verifyGreaterThan(tc.r.balance.E_loss_Wh, 0);
        end
        function socStaysInBounds(tc)
            tc.verifyGreaterThanOrEqual(min(tc.r.soc), 0);
            tc.verifyLessThanOrEqual(max(tc.r.soc), 1);
        end
        function busInsideRegulationWindow(tc)
            c = tc.r.cfg;
            tc.verifyGreaterThanOrEqual(min(tc.r.Vbus), c.bus_min);
            tc.verifyLessThanOrEqual(max(tc.r.Vbus), c.bus_max + 1e-9);
            tc.verifyFalse(any(tc.r.brownout));
        end
        function orbitsReachPeriodicSteadyState(tc)
            S = tc.r.per_orbit;
            tc.verifyEqual(S.DoD_max(end), S.DoD_max(end-1), "AbsTol", 0.01);
        end
        function arrayNeverExceedsAvailablePower(tc)
            tc.verifyLessThanOrEqual(max(tc.r.P_arr - tc.r.P_avail), 1e-9);
        end
        function loadProfileMatchesTable(tc)
            L = epsim.load_table(); o = tc.r.o;
            k = tc.r.t >= o.T*(tc.r.cfg.N_orbits - 1);
            avg = mean(tc.r.per_load(k, :));
            tc.verifyEqual(avg(1), L.P_W(1), "RelTol", 1e-12);                 % always-on
            tc.verifyEqual(avg(6), L.P_W(6)*0.1, "RelTol", 0.02);              % 10 % beacon
            tc.verifyEqual(avg(7), L.P_W(7)*600/o.T, "RelTol", 0.01);          % 10 min window
        end
    end
end
