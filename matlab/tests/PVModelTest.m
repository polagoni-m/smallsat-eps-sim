classdef PVModelTest < matlab.unittest.TestCase
    %PVMODELTEST Single-diode fit, temperature law and string model.
    properties
        ds
        p
    end
    methods (TestClassSetup)
        function setup(tc)
            addpath(fullfile(fileparts(fileparts(mfilename("fullpath")))));
            epsim.guard_path();
            tc.ds = epsim.cell_datasheet("BOL");
            tc.p = epsim.fit_single_diode(tc.ds);
        end
    end
    methods (Test)
        function stcMatchesDatasheet(tc)
            q = epsim.pv_cell_at(tc.p, tc.ds.G_ref, tc.ds.T_ref);
            [Pm, Vm, Im] = epsim.pv_mpp(q);
            tc.verifyEqual(epsim.pv_cell_current(0, q), tc.ds.Isc, "RelTol", 1e-3);
            tc.verifyEqual(fzero(@(V) epsim.pv_cell_current(V, q), [0 4]), tc.ds.Voc, "RelTol", 1e-3);
            tc.verifyEqual(Pm, tc.ds.Pmp, "RelTol", 1e-3);
            tc.verifyEqual(Vm, tc.ds.Vmp, "RelTol", 2e-3);
            tc.verifyEqual(Im, tc.ds.Imp, "RelTol", 2e-3);
        end
        function eolMatchesDatasheet(tc)
            d = epsim.cell_datasheet("EOL"); pe = epsim.fit_single_diode(d);
            [Pm] = epsim.pv_mpp(epsim.pv_cell_at(pe, d.G_ref, d.T_ref));
            tc.verifyEqual(Pm, d.Pmp, "RelTol", 1e-3);
        end
        function vocTemperatureCoefficient(tc)
            v = @(T) fzero(@(V) epsim.pv_cell_current(V, epsim.pv_cell_at(tc.p, tc.ds.G_ref, T)), [0 5]);
            k = (v(tc.ds.T_ref + 50) - v(tc.ds.T_ref))/50;
            tc.verifyEqual(k, tc.ds.dVoc_dT, "AbsTol", 0.05e-3);
        end
        function vmpCoefficientIsPredictedWithinTenPercent(tc)
            [~, V1] = epsim.pv_mpp(epsim.pv_cell_at(tc.p, tc.ds.G_ref, tc.ds.T_ref));
            [~, V2] = epsim.pv_mpp(epsim.pv_cell_at(tc.p, tc.ds.G_ref, tc.ds.T_ref + 50));
            tc.verifyEqual((V2 - V1)/50, tc.ds.dVmp_dT, "RelTol", 0.10);
        end
        function currentDecreasesWithVoltage(tc)
            V = linspace(-0.5, 3.2, 500)';
            I = epsim.pv_cell_current(V, epsim.pv_cell_at(tc.p, 1000, 320));
            tc.verifyTrue(all(diff(I) < 0));
        end
        function residualIsSatisfied(tc)
            q = epsim.pv_cell_at(tc.p, 700, 250);
            V = linspace(0, 3, 50)'; I = epsim.pv_cell_current(V, q);
            r = q.Iph - q.I0*(exp((V + I*q.Rs)/q.a) - 1) - (V + I*q.Rs)/q.Rsh - I;
            tc.verifyLessThan(max(abs(r)), 1e-10);
        end
        function darkCellGivesZeroPower(tc)
            [P, V, I] = epsim.pv_mpp(epsim.pv_cell_at(tc.p, 0, 300));
            tc.verifyEqual([P V I], [0 0 0]);
        end
        function uniformStringIsTenCells(tc)
            q = epsim.pv_cell_at(tc.p, tc.ds.G_ref, tc.ds.T_ref);
            Ic = [0.2; 0.8; 1.1];
            Vs = epsim.pv_string_iv(tc.p, tc.ds.G_ref*ones(1, 10), tc.ds.T_ref, Ic);
            Vc = arrayfun(@(i) fzero(@(V) epsim.pv_cell_current(V, q) - i, [0 3]), Ic);
            tc.verifyEqual(Vs, 10*Vc, "AbsTol", 1e-6);   % bypass diodes stay off
        end
        function shadedCellIsBypassed(tc)
            G = [tc.ds.G_ref*ones(1, 9), 0.2*tc.ds.G_ref];
            Vs = epsim.pv_string_iv(tc.p, G, tc.ds.T_ref, 1.0);   % I above the shaded cell's Isc
            q = epsim.pv_cell_at(tc.p, tc.ds.G_ref, tc.ds.T_ref);
            V9 = 9*fzero(@(V) epsim.pv_cell_current(V, q) - 1.0, [0 3]);
            dV = Vs - V9;                                          % shaded cell + its bypass diode
            tc.verifyLessThan(dV, -0.5);
            tc.verifyGreaterThan(dV, -0.8);                        % datasheet typical Vf 0.8 V
        end
    end
end
