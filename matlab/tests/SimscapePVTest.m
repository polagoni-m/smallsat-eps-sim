classdef (TestTags = {'Simscape'}) SimscapePVTest < matlab.unittest.TestCase
    %SIMSCAPEPVTEST Simscape Solar Cell block and custom component vs the analytic model.
    methods (Test)
        function simscapeMatchesAnalytic(tc)
            addpath(fullfile(fileparts(fileparts(mfilename("fullpath")))));
            epsim.guard_path();
            p = epsim.fit_single_diode(epsim.cell_datasheet());
            T = epsim.pv_iv_simscape(p, [1367 28; 400 -20; 1367 100], tempdir);
            tc.verifyLessThan(max(T.maxErr_block_A), 1e-4);
            tc.verifyLessThan(max(T.maxErr_custom_A), 1e-6);
            tc.verifyEqual(T.Pmp_block_W, T.Pmp_analytic_W, "RelTol", 1e-4);
        end
    end
end
