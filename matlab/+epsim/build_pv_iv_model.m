function mdl = build_pv_iv_model(outDir)
%BUILD_PV_IV_MODEL Generate pv_iv_sweep.slx: voltage sweep of one cell modelled
%   two ways in Simscape: (A) the Simscape Electrical "Solar Cell" block in
%   8-parameter mode with Is2 = 0 (the 5-parameter mode has no shunt resistance) and (B) the custom epslib.pv_array component (Ns=Np=1).
%   Both are swept by an ideal controlled voltage source driven by a ramp.
%   Variables expected in the workspace: G, T_C, V0, Vslope and the fitted
%   parameters p_* (see epsim.pv_iv_simscape).
mdl = "pv_iv_sweep";
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl);
load_system("simulink"); load_system("fl_lib"); load_system("ee_lib"); load_system("nesl_utility");
L = @epsim.sl_lib; A = @(lib, name, varargin) add_block(L(lib), mdl + "/" + name, varargin{:});

A("solver", "Solver");
A("gnd", "GndA"); A("gnd", "GndB"); A("gnd", "GndS");
add_block("simulink/Sources/Ramp", mdl + "/Ramp", "Slope", "Vslope", "InitialOutput", "V0", "Start", "0");
add_block("simulink/Sources/Constant", mdl + "/Gconst", "Value", "G");
add_block("simulink/Sources/Constant", mdl + "/Tconst", "Value", "T_C + 273.15");
A("s2ps", "S2PS_V"); A("s2ps", "S2PS_G", "Unit", "W/m^2"); A("s2ps", "S2PS_G2", "Unit", "W/m^2");
A("s2ps", "S2PS_T", "Unit", "K");
A("cvs", "VsrcA"); A("cvs", "VsrcB");
A("isens", "IsensA"); A("isens", "IsensB");
A("ps2s", "PS2S_IA", "Unit", "A"); A("ps2s", "PS2S_IB", "Unit", "A");
A("solar", "SolarCell", ...
    "prm", "ee.enum.sources.solar_cell_prm.eightParameter", "Is2", "0", "N2", "2", ...
    "Is", "p_I0", "Iph", "p_Iph", "Ir0", "p_Gref", "ec", "p_n", "Rs", "p_Rs", "Rp", "p_Rsh", ...
    "N_series", "1", "N_parallel", "1", "TIPH1", "p_TIPH1", "EG", "p_EG", "TXIS1", "p_XTI", ...
    "Tmeas", "p_Tref_C", "Tmeas_unit", "degC", "TFIXED", "T_C", "TFIXED_unit", "degC");
A("sscomp", "PVcustom"); set_param(mdl + "/PVcustom", "SourceFile", "epslib.pv_array");
set_param(mdl + "/PVcustom", "Iph0", "p_Iph", "I0ref", "p_I0", "N", "p_n", "Rs", "p_Rs", ...
    "Rsh", "p_Rsh", "Gref", "p_Gref", "Tref", "p_Tref_C + 273.15", "XTI", "p_XTI", "EG", "p_EG", ...
    "TIPH1", "p_TIPH1", "Ns", "1", "Np", "1");
for nm = ["IA", "IB", "V"]
    add_block("simulink/Sinks/To Workspace", mdl + "/TW_" + nm, "VariableName", nm, ...
        "SaveFormat", "Array", "SampleTime", "Ts_log");
end

c = @(a, pa, b, pb) epsim.sl_link(mdl, a, pa, b, pb);
% sweep source
c("Ramp", "O1", "S2PS_V", "I1");
c("Ramp", "O1", "TW_V", "I1");
c("S2PS_V", "R1", "VsrcA", "R1");
c("S2PS_V", "R1", "VsrcB", "R1");
% branch A: Solar Cell block   (Solar Cell ports: L1 = Ir, L2 = +, R1 = -)
c("Gconst", "O1", "S2PS_G", "I1");
c("S2PS_G", "R1", "SolarCell", "L1");
c("VsrcA", "L1", "IsensA", "L1");
c("IsensA", "R2", "SolarCell", "L2");
c("SolarCell", "R1", "GndA", "L1");
c("VsrcA", "R2", "GndA", "L1");
c("IsensA", "R1", "PS2S_IA", "L1");
c("PS2S_IA", "O1", "TW_IA", "I1");
% branch B: custom component   (ports: L1 = G, L2 = T, L3 = +, R1 = -)
c("Gconst", "O1", "S2PS_G2", "I1");
c("Tconst", "O1", "S2PS_T", "I1");
c("S2PS_G2", "R1", "PVcustom", "L1");
c("S2PS_T", "R1", "PVcustom", "L2");
c("VsrcB", "L1", "IsensB", "L1");
c("IsensB", "R2", "PVcustom", "L3");
c("PVcustom", "R1", "GndB", "L1");
c("VsrcB", "R2", "GndB", "L1");
c("IsensB", "R1", "PS2S_IB", "L1");
c("PS2S_IB", "O1", "TW_IB", "I1");
c("Solver", "R1", "GndS", "L1");
c("GndS", "L1", "GndA", "L1");

set_param(mdl, "StopTime", "1", "Solver", "ode23t", "MaxStep", "1e-3", "RelTol", "1e-6", "AbsTol", "1e-9");
Simulink.BlockDiagram.arrangeSystem(mdl);
if nargin > 0
    save_system(mdl, fullfile(outDir, mdl + ".slx"));
end
end
