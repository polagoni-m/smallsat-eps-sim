function ds = cell_datasheet(condition)
%CELL_DATASHEET Published electrical data for the AZUR SPACE 3G30-Advanced (6x12) CIC.
%   ds = epsim.cell_datasheet()        -> beginning-of-life (BOL) values
%   ds = epsim.cell_datasheet("EOL")   -> after 1 MeV electron fluence 1E15 e/cm^2
%
%   Source: AZUR SPACE Solar Power GmbH, "TJ 3G30-Advanced (6x12)",
%   datasheet DB 00010893-01, issue date 11-Apr-2025, page 2.
%   Values are the "CIC" (cell + interconnect + coverglass) columns, measured
%   under AM0 WRC spectrum, 1367 W/m^2, T = 28 degC.
%   Temperature coefficients are "Cell or CIC" values (range 28-140 degC).
%
%   All quantities are SI (A, V, K, W/m^2, m^2).

if nargin < 1
    condition = "BOL";
end

ds.source = "AZUR SPACE 3G30-Advanced (6x12) datasheet DB 00010893-01 (11-Apr-2025)";
ds.G_ref  = 1367;          % W/m^2, AM0 reference irradiance
ds.T_ref  = 28 + 273.15;   % K, measurement temperature
ds.area   = 71.25e-4;      % m^2, cell area (assembly glass area 72.65 cm^2)
ds.area_glass = 72.65e-4;  % m^2
ds.absorptivity = 0.91;    % threshold absorptivity 0.91 (100 um AR coverglass)
ds.bypass_vf_max = 0.8;    % V at 620 mA, typical value, external Si protection diode (assemblies)

switch upper(string(condition))
    case "BOL"
        ds.condition = "BOL";
        ds.Voc = 2.700;  ds.Isc = 1.200;  ds.Vmp = 2.400;  ds.Imp = 1.170;
        ds.eff_1367 = 0.288;
        % temperature coefficients, BOL column
        ds.dVoc_dT = -6.2e-3;  ds.dIsc_dT = 0.85e-3;
        ds.dVmp_dT = -6.7e-3;  ds.dImp_dT = 0.57e-3;
    case "EOL"
        ds.condition = "EOL (1 MeV e-, 1E15 e/cm^2)";
        ds.Voc = 2.519;  ds.Isc = 1.156;  ds.Vmp = 2.220;  ds.Imp = 1.124;
        ds.eff_1367 = 0.256;
        % temperature coefficients, 1E15 column
        ds.dVoc_dT = -6.7e-3;  ds.dIsc_dT = 0.90e-3;
        ds.dVmp_dT = -7.2e-3;  ds.dImp_dT = 0.66e-3;
    otherwise
        error("epsim:cell_datasheet:condition", "Unknown condition '%s' (use BOL or EOL).", condition);
end
ds.Pmp = ds.Vmp * ds.Imp;
end
