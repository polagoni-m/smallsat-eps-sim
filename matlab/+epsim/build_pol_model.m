function mdl = build_pol_model(outDir)
%BUILD_POL_MODEL Generate pol_buck_avg.slx: 5 V average-model buck POL with a
%   PIDF voltage loop and a load-current step (I_lo -> I_hi -> I_lo).
%   Workspace variables: Vin, Vref, L_H, RL, C_F, Resr, Rload, dI, t_on, t_off,
%   Kp, Ki, Kd, Tf, tau_s, D_max.
mdl = "pol_buck_avg";
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl);
load_system("simulink"); load_system("fl_lib"); load_system("nesl_utility");
L = @epsim.sl_lib; A = @(lib, name, varargin) add_block(L(lib), mdl + "/" + name, varargin{:});
S = @(src, name, varargin) add_block(src, mdl + "/" + name, varargin{:});
A("solver", "Solver"); A("gnd", "Gnd");
A("cvs", "Port_out"); A("ind", "L", "l", "L_H"); A("res", "RL", "R", "RL");
A("cap", "C", "c", "C_F"); A("res", "ESR", "R", "Resr"); A("res", "Rload", "R", "Rload");
A("ccs", "Istep"); A("vsens", "Vsens");
A("s2ps", "S2PS_v", "Unit", "V"); A("s2ps", "S2PS_i", "Unit", "A"); A("ps2s", "PS2S_v", "Unit", "V");
S("simulink/Sources/Constant", "Vref", "Value", "Vref");
S("simulink/Sources/Constant", "Vin", "Value", "Vin");
S("simulink/Math Operations/Sum", "Err", "Inputs", "+-");
S("simulink/Continuous/Transfer Fcn", "Sense", "Numerator", "1", "Denominator", "[tau_s 1]");
S("simulink/Continuous/PID Controller", "PI", "Controller", "PID", "P", "Kp", "I", "Ki", "D", "Kd", "N", "1/Tf", ...
    "LimitOutput", "on", "UpperSaturationLimit", "D_max", "LowerSaturationLimit", "0", ...
    "AntiWindupMode", "clamping", "InitialConditionForIntegrator", "Vref/Vin");
S("simulink/Math Operations/Product", "DxVin");
S("simulink/Sources/Step", "Step_on", "Time", "t_on", "After", "dI");
S("simulink/Sources/Step", "Step_off", "Time", "t_off", "After", "-dI");
S("simulink/Math Operations/Sum", "Iload", "Inputs", "++");
S("simulink/Sinks/To Workspace", "TW_v", "VariableName", "vout", "SaveFormat", "Array", "SampleTime", "Ts_log");
S("simulink/Sinks/To Workspace", "TW_d", "VariableName", "duty", "SaveFormat", "Array", "SampleTime", "Ts_log");

c = @(a, pa, b, pb) epsim.sl_link(mdl, a, pa, b, pb);
c("Port_out", "R2", "Gnd", "L1"); c("Port_out", "L1", "L", "L1"); c("L", "R1", "RL", "L1");
c("RL", "R1", "ESR", "L1"); c("ESR", "R1", "C", "L1"); c("C", "R1", "Gnd", "L1");
c("RL", "R1", "Rload", "L1"); c("Rload", "R1", "Gnd", "L1");
c("RL", "R1", "Istep", "R2"); c("Istep", "L1", "Gnd", "L1");      % draws load step from vout
c("RL", "R1", "Vsens", "L1"); c("Vsens", "R2", "Gnd", "L1");
c("Solver", "R1", "Gnd", "L1");
c("Vsens", "R1", "PS2S_v", "L1");
c("PS2S_v", "O1", "Sense", "I1"); c("Vref", "O1", "Err", "I1"); c("Sense", "O1", "Err", "I2");
c("Err", "O1", "PI", "I1"); c("PI", "O1", "DxVin", "I1"); c("Vin", "O1", "DxVin", "I2");
c("DxVin", "O1", "S2PS_v", "I1"); c("S2PS_v", "R1", "Port_out", "R1");
c("Step_on", "O1", "Iload", "I1"); c("Step_off", "O1", "Iload", "I2");
c("Iload", "O1", "S2PS_i", "I1"); c("S2PS_i", "R1", "Istep", "R1");
c("PS2S_v", "O1", "TW_v", "I1"); c("PI", "O1", "TW_d", "I1");
set_param(mdl, "Solver", "ode23t", "RelTol", "1e-6", "MaxStep", "1e-6", "StopTime", "t_end");
Simulink.BlockDiagram.arrangeSystem(mdl);
if nargin > 0
    save_system(mdl, fullfile(outDir, mdl + ".slx"));
end
end
