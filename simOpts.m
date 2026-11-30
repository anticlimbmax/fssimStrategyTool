function o = simOpts(F, cfg, tyreChange)
if nargin < 3, tyreChange = true; end
o.rho = cfg.fuelDensity; o.margin = cfg.fuelMargin; o.refuel = cfg.allowRefuel;
o.tyreChange = tyreChange; o.tyreTime = cfg.pitTyreTime; o.fplPlan = F.fpl; o.pitPerLitre = cfg.pitPerLitre;
% carry enough extra fuel per lap to cover fuel-use uncertainty at the chosen risk level
o.marginPerLap = cfg.fuelRiskZ * sqrt(F.fplSE^2 + (cfg.fplRelSD*F.fpl)^2);
end
