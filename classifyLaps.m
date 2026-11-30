function [L, ident] = classifyLaps(L, cfg)
% CLASSIFYLAPS  Label every eligible lap Push (1), Race pace (2) or Managing (3),
% and drop outliers. Two-pass: robust fit -> residuals -> classes -> refit.
n   = numel(L.lapIndex);
el0 = L.reason == 0;
ident = checkIdentifiability(L, el0, cfg);
cls = zeros(n,1); cls(el0) = 2;
fit = el0;
for it = 1:(cfg.classIters+1)
    [X, y] = lapDesign(L, true, cfg);
    b    = robustLS(X(fit,:), y(fit), kPrior(cfg));
    pred = X*b;  r = y - pred;
    ref  = qtile(r(el0 & L.reason==0), 0.10);
    pct  = 100*(r - ref)./L.lapTime;
    L.reason(L.reason==8) = 0;                 % re-evaluate outliers each pass
    out  = (L.reason==0) & (pct > cfg.outlierPct);
    L.reason(out) = 8;
    el   = L.reason == 0;
    cls  = zeros(n,1);
    cls(el) = 2;
    cls(el & pct <= cfg.pushPct & L.effort >= cfg.pushEmin) = 1;
    cls(el & (pct > cfg.racePct | L.effort < cfg.manageEmax)) = 3;
    fit  = cls==1 | cls==2;
end
L.class   = cls;
L.pctOff  = pct;
L.className = {'excluded','push','race pace','managing'};
end

function [X, y] = lapDesign(L, useFuel, cfg)
a = L.age;
if useFuel
    X = [ones(size(a)) L.fuelKg a a.^2];  y = L.lapTime;
else
    X = [ones(size(a)) a a.^2];           y = L.lapTime - cfg.kFixedPerKg*L.fuelKg;
end
end

function pr = kPrior(cfg)
pr = struct('col',2,'mu',cfg.kFixedPerKg,'w',cfg.kPriorSigma/cfg.kPriorSD);
end
