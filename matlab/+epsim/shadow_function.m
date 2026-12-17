function nu = shadow_function(t, o)
%SHADOW_FUNCTION Fraction of the solar disk visible (0 = umbra, 1 = full Sun).
%   nu = epsim.shadow_function(t, o) for times t (s) on the circular orbit o
%   (epsim.orbit_params). Conical shadow with umbra and penumbra from the
%   overlap of the apparent solar and Earth disks (Montenbruck & Gill,
%   Satellite Orbits, 2000, Sec. 3.4.2). The Sun direction is fixed during
%   the simulation; t = 0 is the sub-solar point (orbit noon), so eclipse is
%   centred on t = T/2. Atmospheric refraction/absorption is ignored.
c = epsim.constants();
sun = c.AU*[cos(o.beta); 0; sin(o.beta)];
th = o.n*t(:).';
r = o.r*[cos(th); sin(th); zeros(size(th))];
d = sun - r;                               % satellite -> Sun
dn = vecnorm(d); rn = vecnorm(r);
a = asin(c.R_S./dn);                       % apparent solar radius
b = asin(c.R_E./rn);                       % apparent Earth radius
cc = acos(max(-1, min(1, sum(-r.*d)./(rn.*dn))));   % separation of disk centres
nu = ones(size(th));
umb = cc < (b - a);
nu(umb) = 0;
part = ~umb & cc < (a + b);
if any(part)
    A_ = a(part); B_ = b(part); C_ = cc(part);
    x = (C_.^2 + A_.^2 - B_.^2)./(2*C_);
    y = sqrt(max(A_.^2 - x.^2, 0));
    area = A_.^2.*acos(max(-1,min(1,x./A_))) + B_.^2.*acos(max(-1,min(1,(C_ - x)./B_))) - C_.*y;
    nu(part) = 1 - area./(pi*A_.^2);
end
nu = reshape(nu, size(t));
end
