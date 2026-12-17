function p = sl_lib(name)
%SL_LIB Library paths of the Simulink / Simscape blocks used by the model builders.
nl = newline;
switch name
    case "solar",   p = 'ee_lib/Sources/Solar Cell';
    case "cvs",     p = ['fl_lib/Electrical/Electrical Sources/Controlled Voltage' nl 'Source'];
    case "ccs",     p = ['fl_lib/Electrical/Electrical Sources/Controlled Current' nl 'Source'];
    case "dcv",     p = 'fl_lib/Electrical/Electrical Sources/DC Voltage Source';
    case "isens",   p = 'fl_lib/Electrical/Electrical Sensors/Current Sensor';
    case "vsens",   p = 'fl_lib/Electrical/Electrical Sensors/Voltage Sensor';
    case "cap",     p = 'fl_lib/Electrical/Electrical Elements/Capacitor';
    case "ind",     p = 'fl_lib/Electrical/Electrical Elements/Inductor';
    case "res",     p = 'fl_lib/Electrical/Electrical Elements/Resistor';
    case "gnd",     p = 'fl_lib/Electrical/Electrical Elements/Electrical Reference';
    case "s2ps",    p = ['nesl_utility/Simulink-PS' nl 'Converter'];
    case "ps2s",    p = ['nesl_utility/PS-Simulink' nl 'Converter'];
    case "solver",  p = ['nesl_utility/Solver' nl 'Configuration'];
    case "sscomp",  p = ['nesl_utility/Simscape' nl 'Component'];
    case "psprod",  p = 'fl_lib/Physical Signals/Functions/PS Product';
    otherwise, error("epsim:sl_lib:name", "Unknown block %s", name);
end
end
