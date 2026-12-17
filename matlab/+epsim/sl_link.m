function sl_link(sys, a, pa, b, pb)
%SL_LINK Connect two block ports by handle. Port spec: "L1","R2" (Simscape
%   conserving / physical-signal ports, LConn/RConn) or "I1","O1" (Simulink
%   inports / outports). Used by the epsim.build_* model generators.
ha = port_handle(sys + "/" + a, pa);
hb = port_handle(sys + "/" + b, pb);
add_line(sys, ha, hb, "autorouting", "off");
end

function h = port_handle(blk, spec)
ph = get_param(blk, "PortHandles");
spec = char(spec);
k = str2double(spec(2:end));
switch spec(1)
    case "L", h = ph.LConn(k);
    case "R", h = ph.RConn(k);
    case "I", h = ph.Inport(k);
    case "O", h = ph.Outport(k);
    otherwise, error("epsim:sl_link:port", "Bad port spec %s", spec);
end
end
