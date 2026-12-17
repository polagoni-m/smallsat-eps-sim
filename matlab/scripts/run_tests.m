function results = run_tests()
%RUN_TESTS Run all matlab.unittest tests and save a summary to results/.
%   From a shell:  matlab -batch "addpath('matlab/scripts'); run_tests"
import matlab.unittest.TestSuite
import matlab.unittest.TestRunner
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
addpath(fullfile(root, "matlab"));
epsim.guard_path();
cache = fullfile(tempdir, "smallsat_eps_sim_cache");
if ~isfolder(cache), mkdir(cache); end
Simulink.fileGenControl("set", "CacheFolder", cache, "CodeGenFolder", cache, "createDir", true);
suite = TestSuite.fromFolder(fullfile(root, "matlab", "tests"));
runner = TestRunner.withTextOutput;
results = runner.run(suite);
T = table(results);
lines = strings(0);
lines(end+1) = sprintf("MATLAB %s", version);
lines(end+1) = sprintf("Run: %s", string(datetime("now", "Format", "yyyy-MM-dd HH:mm")));
lines(end+1) = sprintf("Tests: %d  Passed: %d  Failed: %d  Incomplete: %d  Duration: %.1f s", ...
    numel(results), nnz([results.Passed]), nnz([results.Failed]), nnz([results.Incomplete]), sum([results.Duration]));
lines(end+1) = "";
for k = 1:height(T)
    st = "PASS"; if T.Failed(k), st = "FAIL"; elseif T.Incomplete(k), st = "INCOMPLETE"; end
    lines(end+1) = sprintf("%-10s %7.2f s  %s", st, T.Duration(k), string(T.Name(k))); %#ok<AGROW>
end
lines(end+1) = "";
lines(end+1) = sprintf("Passed: %d, Failed: %d", nnz([results.Passed]), nnz([results.Failed]));
writelines(lines, fullfile(root, "results", "matlab_test_results.txt"));
disp(join(lines, newline));
end
