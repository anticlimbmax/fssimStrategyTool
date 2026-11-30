function ident = checkIdentifiability(L, el, cfg)
% Can fuel mass and tyre age be separated in the data you collected?
ident.warnings = {};
fuelL = L.fuelKg(el)/cfg.fuelDensity;
age   = L.age(el);
ident.n        = nnz(el);
ident.nSets    = numel(unique(L.tyreSet(el)));
ident.fuelRange= max(fuelL) - min(fuelL);
ident.ageMax   = max(age);
if numel(age) > 3 && std(fuelL) > 0 && std(age) > 0
    c = corrcoef(fuelL, age); r = c(1,2);
else
    r = NaN;
end
ident.corr = r;
ident.vif  = 1/(1 - r^2);
ident.fuelOK = ident.fuelRange >= cfg.fuelRangeMinL && isfinite(ident.vif) && ident.vif < cfg.vifMax;
if ~ident.fuelOK
    ident.warnings{end+1} = sprintf(['Fuel effect (k) is NOT identifiable from this data ' ...
        '(range %.1f L, fuel/age VIF %.1f). k is therefore held close to the prior %.3f s/kg (cfg.kFixedPerKg). ' ...
        'Add a run with a different starting fuel load on fresh tyres.'], ...
        ident.fuelRange, ident.vif, cfg.kFixedPerKg);
end
if ident.n < 8
    ident.warnings{end+1} = sprintf('Only %d usable laps - fits will be weak.', ident.n);
end
if ~L.wearUsed
    ident.warnings{end+1} = 'Tyre wear channel did not change: tyre sets were inferred from pit stops.';
end
end
