function F = fitModels(L, ident, cfg)
% FITMODELS  Lap time model  t = c0 + k*fuel_kg + a1*age + a2*age^2 + a3*max(age-cliff,0)
% Chooses linear / quadratic / piecewise (cliff) tyre model by AICc, then bootstraps
% the laps to get parameter uncertainty for the Monte Carlo.
m   = L.class==1 | L.class==2;
t   = L.lapTime(m);  age = L.age(m);  fkg = L.fuelKg(m);
useFuel = true;     % k is always fitted, regularised towards cfg.kFixedPerKg (see robustLS)
types = {'linear','quadratic','piecewise'};
res = struct('type',{},'p',{},'aicc',{},'rss',{});
for i = 1:3
    [p, rss, npar] = fitOne(types{i}, t, age, fkg, useFuel, cfg);
    if isempty(p), continue; end
    n = numel(t);
    aic = n*log(max(rss,1e-12)/n) + 2*npar;
    if n-npar-1 > 0, aic = aic + 2*npar*(npar+1)/(n-npar-1); else aic = Inf; end
    res(end+1) = struct('type',types{i},'p',p,'aicc',aic,'rss',rss); %#ok<AGROW>
end
a = [res.aicc];
order = {'linear','quadratic','piecewise'};
pick = 1;
for i = 1:3                                          % simplest model within 2 AICc of best
    j = find(strcmp({res.type}, order{i}));
    if ~isempty(j) && res(j).aicc <= min(a) + 2, pick = j; break; end
end
F.type  = res(pick).type;
F.p     = res(pick).p;                               % [c0 k a1 a2 a3 cliff]
F.aicc  = res;
F.useFuel = useFuel;
F.n     = numel(t);
F.maxAgeFit = max(age);
obs = L.complete & ~L.pit & L.invalid==0;          % any clean lap shows how old the tyres got
F.maxAge = max([age; L.age(obs)]);
F.rho   = cfg.fuelDensity;

pred = F.p(1) + F.p(2)*fkg + tyreEffect(F.p, age);
resid = (L.lapTime(m)) - pred;
F.sigma = max(1.4826*median(abs(resid - median(resid))), 1e-3);
F.age = age;  F.tcorr = L.lapTime(m) - F.p(2)*fkg;   % fuel-corrected times (for plots)

% ---- bootstrap: resample laps, refit the chosen model -------------------
nb = cfg.nBoot; P = nan(nb,6); n = numel(t);
for b = 1:nb
    ii = randi(n, n, 1);
    if numel(unique(age(ii))) < 3, continue; end
    p = fitOne(F.type, t(ii), age(ii), fkg(ii), useFuel, cfg);
    if ~isempty(p), P(b,:) = p; end
end
P = P(all(isfinite(P),2) & P(:,2) >= 0,:);   % prior: more fuel cannot make the car faster (k >= 0)
if isempty(P), P = F.p; end
F.Pboot = P;

% ---- fuel use per lap ---------------------------------------------------
% Estimate 1: drop in fuel between the START of consecutive clean laps (no pit, no refuel).
% Estimate 2: in-lap drop on the fitted laps (old method, covers ~99% of the lap).
n_ = numel(L.lapIndex); d1 = nan(n_-1,1);
for i = 1:n_-1
    if L.lapIndex(i+1) == L.lapIndex(i)+1 && ~L.pit(i) && ~L.pit(i+1) && L.complete(i) && L.complete(i+1) ...
            && ~L.refuel(i+1)
        d1(i) = L.fuelStart(i) - L.fuelStart(i+1);
    end
end
d1 = d1(isfinite(d1) & d1 > 0.01);
fu = L.fuelUsed(m);
F.fplAssumed = false;
if ~isempty(cfg.fplOverride)
    F.fpl = cfg.fplOverride; F.fplSE = 0.02*F.fpl; src = 'cfg.fplOverride';
elseif numel(d1) >= 3
    F.fpl = median(d1); F.fplSE = max(1.4826*median(abs(d1-median(d1))),1e-3)/sqrt(numel(d1)); src = 'lap-to-lap fuel drop';
elseif ~isempty(fu) && median(fu) > 0.01
    F.fpl = median(fu); F.fplSE = max(1.4826*median(abs(fu-median(fu))),1e-3)/sqrt(numel(fu)); src = 'in-lap fuel drop';
else
    F.fpl = cfg.fplFallback; F.fplSE = 0.1*cfg.fplFallback; F.fplAssumed = true; src = 'fallback';
end
fprintf('Fuel per lap: %.3f L (%s) | lap-to-lap median %.3f (n=%d) | in-lap median %.3f (n=%d)\n', F.fpl, src, ...
    median([d1; NaN(0,1)],'omitnan'), numel(d1), median([fu; NaN(0,1)],'omitnan'), numel(fu));

% ---- pit loss -------------------------------------------------------------
F.pit = measurePitLoss(L, F, cfg);
F.warnings = ident.warnings;
if F.fplAssumed, F.warnings{end+1} = 'Fuel channel showed no consumption: using cfg.fplFallback.'; end
if F.pit.assumed, F.warnings{end+1} = sprintf('No complete pit stop measured: using cfg.pitLossDefault = %.1f s.', cfg.pitLossDefault); end
end

function [p, rss, npar] = fitOne(type, t, age, fkg, useFuel, cfg)
p = []; rss = Inf; npar = 0;
X0 = ones(numel(t),1);
if useFuel, X0 = [X0 fkg]; end
switch type
    case 'linear'
        [b, w] = robustLS([X0 age], t, kPrior(cfg));   npar = size(X0,2)+1+1;
        p = pack(b, useFuel, cfg, 1, 0, 0, 0);
        r = t - [X0 age]*b; rss = sum(w.*r.^2) + 1e-12*sum(r.^2);
    case 'quadratic'
        [b, w] = robustLS([X0 age age.^2], t, kPrior(cfg));  npar = size(X0,2)+2+1;
        p = pack(b, useFuel, cfg, 1, 1, 0, 0);
        r = t - [X0 age age.^2]*b; rss = sum(w.*r.^2) + 1e-12*sum(r.^2);
    case 'piecewise'
        grid = (min(age)+1):(max(age)-2);
        best = Inf;
        for c = grid
            X = [X0 age max(age-c,0)];
            [b, w] = robustLS(X, t, kPrior(cfg));
            r = t - X*b; q = sum(w.*r.^2) + 1e-12*sum(r.^2);
            if q < best, best = q; bb = b; cc = c; end
        end
        if isfinite(best)
            p = pack(bb, useFuel, cfg, 1, 0, 1, cc); rss = best; npar = size(X0,2)+2+1+1;
        end
end
end

function p = pack(b, useFuel, cfg, hasA1, hasA2, hasA3, cliff) %#ok<INUSL>
% -> [c0 k a1 a2 a3 cliff]
if useFuel, c0 = b(1); k = b(2); rest = b(3:end); else, c0 = b(1); k = cfg.kFixedPerKg; rest = b(2:end); end
a1 = rest(1); a2 = 0; a3 = 0;
if hasA2, a2 = rest(2); end
if hasA3, a3 = rest(2); end
p = [c0 k a1 a2 a3 cliff];
end

function pr = kPrior(cfg)
pr = struct('col',2,'mu',cfg.kFixedPerKg,'w',cfg.kPriorSigma/cfg.kPriorSD);
end
