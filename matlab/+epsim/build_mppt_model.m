function mdl = build_mppt_model(outDir)
%BUILD_MPPT_MODEL Generate mppt_buck_avg.slx: PV array -> average-model buck
%   MPPT converter -> fixed battery voltage, with a discrete MPPT controller.
%
%   Average (state-space averaged) buck model, valid below the switching
%   frequency; switching ripple and device losses are NOT represented:
%       Cin dVpv/dt = Ipv - D*iL           (input port draws D*iL)
%       L   diL/dt  = D*Vpv - RL*iL - v_D - Vbat (output port applies D*Vpv)
%   An output blocking diode (piecewise-linear, Vf_block, 10 mohm) keeps iL >= 0,
%   so the battery cannot back-feed the dark array during eclipse.
%   Workspace variables: Gin, Tin ([t value] matrices), alg, Ts_mppt, D0,
%   Vbat, Vf_block, D_wake, L_H, RL, Cin, and the array parameters a_* (epsim.mppt_simscape).
mdl = "mppt_buck_avg";
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl);
load_system("simulink"); load_system("fl_lib"); load_system("nesl_utility");
L = @epsim.sl_lib; A = @(lib, name, varargin) add_block(L(lib), mdl + "/" + name, varargin{:});
S = @(src, name, varargin) add_block(src, mdl + "/" + name, varargin{:});

A("solver", "Solver"); A("gnd", "Gnd");
S("simulink/Sources/From Workspace", "G_in", "VariableName", "Gin", "Interpolate", "on");
S("simulink/Sources/From Workspace", "T_in", "VariableName", "Tin", "Interpolate", "on");
A("s2ps", "S2PS_G", "Unit", "W/m^2"); A("s2ps", "S2PS_T", "Unit", "K");
A("sscomp", "PVarray"); set_param(mdl + "/PVarray", "SourceFile", "epslib.pv_array");
set_param(mdl + "/PVarray", "Iph0", "a_Iph", "I0ref", "a_I0", "N", "a_n", "Rs", "a_Rs", ...
    "Rsh", "a_Rsh", "Gref", "a_Gref", "Tref", "a_Tref", "XTI", "a_XTI", "EG", "a_EG", ...
    "TIPH1", "a_TIPH1", "Ns", "a_Ns", "Np", "a_Np");
A("isens", "Isens_pv"); A("vsens", "Vsens_pv"); A("cap", "Cin", "c", "Cin");
A("ccs", "Port_in"); A("cvs", "Port_out");
A("ind", "L", "l", "L_H"); A("res", "RL", "R", "RL"); A("isens", "Isens_L");
A("cvs", "Battery");
% output blocking (OR-ing) diode: stops the battery back-feeding the array;
% Goff = 1e-4 S leakage keeps the DAE well conditioned at the dark/light transitions
add_block("fl_lib/Electrical/Electrical Elements/Diode", mdl + "/Dblock", "Vf", "Vf_block", "Ron", "0.01", "Goff", "1e-4"); S("simulink/Sources/Constant", "Vbat_c", "Value", "Vbat");
A("s2ps", "S2PS_Vbat", "Unit", "V");
A("psprod", "Prod_in"); A("psprod", "Prod_out");
A("ps2s", "PS2S_V", "Unit", "V"); A("ps2s", "PS2S_I", "Unit", "A");
A("s2ps", "S2PS_D", "Unit", "1");
S("simulink/Discrete/Zero-Order Hold", "ZOH_V", "SampleTime", "Ts_mppt");
S("simulink/Discrete/Zero-Order Hold", "ZOH_I", "SampleTime", "Ts_mppt");
S("simulink/Sources/Constant", "alg_c", "Value", "alg");
% one-sample computation delay: breaks the algebraic loop and models the
% controller update latency
S("simulink/Discrete/Unit Delay", "Delay", "SampleTime", "Ts_mppt", "InitialCondition", "D_wake");
S("simulink/User-Defined Functions/MATLAB Function", "MPPT");
S("simulink/Math Operations/Product", "Ppv");
S("simulink/Continuous/Integrator", "Epv");
for nm = ["Vlog", "Ilog", "Dlog"]
    S("simulink/Sinks/To Workspace", "TW_" + nm, "VariableName", nm, "SaveFormat", "Array", "SampleTime", "Ts_mppt");
end
S("simulink/Sinks/To Workspace", "TW_E", "VariableName", "Elog", "SaveFormat", "Array", "SampleTime", "Ts_mppt");

rt = sfroot;
ch = rt.find("-isa", "Stateflow.EMChart", "Path", char(mdl + "/MPPT"));
ch.Script = sprintf([ ...
    'function D = mppt(V, I, alg)\n' ...
    '%%#codegen\n' ...
    'persistent s\n' ...
    'prm = epsim.mppt_defaults();\n' ...
    'if isempty(s)\n' ...
    '    s = epsim.mppt_init(prm.D_wake);\n' ...
    'end\n' ...
    '[D, s] = epsim.mppt_step(alg, V, I, s, prm);\n']);

c = @(a, pa, b, pb) epsim.sl_link(mdl, a, pa, b, pb);
c("G_in", "O1", "S2PS_G", "I1"); c("T_in", "O1", "S2PS_T", "I1");
c("S2PS_G", "R1", "PVarray", "L1"); c("S2PS_T", "R1", "PVarray", "L2");
% PV + -> current sensor -> node A ; PV - -> ground
c("PVarray", "L3", "Isens_pv", "L1");
c("PVarray", "R1", "Gnd", "L1");
c("Isens_pv", "R2", "Cin", "L1");
c("Cin", "R1", "Gnd", "L1");
c("Isens_pv", "R2", "Vsens_pv", "L1"); c("Vsens_pv", "R2", "Gnd", "L1");
% input port: current D*iL drawn from node A (tail = A, head = ground)
c("Isens_pv", "R2", "Port_in", "R2"); c("Port_in", "L1", "Gnd", "L1");
% output port: voltage D*Vpv -> L -> RL -> sensor -> battery
c("Port_out", "R2", "Gnd", "L1");
c("Port_out", "L1", "L", "L1"); c("L", "R1", "RL", "L1"); c("RL", "R1", "Isens_L", "L1");
c("Isens_L", "R2", "Dblock", "L1"); c("Dblock", "R1", "Battery", "L1"); c("Battery", "R2", "Gnd", "L1");
c("Vbat_c", "O1", "S2PS_Vbat", "I1"); c("S2PS_Vbat", "R1", "Battery", "R1");
c("Solver", "R1", "Gnd", "L1");
% physical-signal products
c("S2PS_D", "R1", "Prod_in", "L1"); c("Isens_L", "R1", "Prod_in", "L2"); c("Prod_in", "R1", "Port_in", "R1");
c("S2PS_D", "R1", "Prod_out", "L1"); c("Vsens_pv", "R1", "Prod_out", "L2"); c("Prod_out", "R1", "Port_out", "R1");
% controller
c("Vsens_pv", "R1", "PS2S_V", "L1"); c("Isens_pv", "R1", "PS2S_I", "L1");
c("PS2S_V", "O1", "ZOH_V", "I1"); c("PS2S_I", "O1", "ZOH_I", "I1");
c("ZOH_V", "O1", "MPPT", "I1"); c("ZOH_I", "O1", "MPPT", "I2"); c("alg_c", "O1", "MPPT", "I3");
c("MPPT", "O1", "Delay", "I1"); c("Delay", "O1", "S2PS_D", "I1");
c("ZOH_V", "O1", "TW_Vlog", "I1"); c("ZOH_I", "O1", "TW_Ilog", "I1"); c("MPPT", "O1", "TW_Dlog", "I1");
c("PS2S_V", "O1", "Ppv", "I1"); c("PS2S_I", "O1", "Ppv", "I2"); c("Ppv", "O1", "Epv", "I1");
c("Epv", "O1", "TW_E", "I1");

set_param(mdl, "Solver", "ode23t", "RelTol", "1e-4", "MaxStep", "0.05");
Simulink.BlockDiagram.arrangeSystem(mdl);
if nargin > 0
    save_system(mdl, fullfile(outDir, mdl + ".slx"));
end
end
