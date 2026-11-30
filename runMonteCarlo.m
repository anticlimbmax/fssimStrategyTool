function MC = runMonteCarlo(F, E, cfg)
% RUNMONTECARLO  Re-run the shortlisted strategies through the SAME random draws
% (common random numbers) and compare mean, spread, regret, win probability.
rng(cfg.seed);
D = cfg.nMC; N = E.N;
% ---- choose strategies: top-K viable + best viable and best rejected per stop count
feas = find(E.feasible);
[~,o] = sort(E.tot(feas)); sel = feas(o(1:min(cfg.topK, numel(feas))))';
for m = 0:cfg.maxStops
    idx = find(E.m==m & E.feasible);
    if ~isempty(idx), [~,j] = min(E.tot(idx)); sel(end+1) = idx(j); end %#ok<AGROW>
end
isRej = false(1,0);
for m = 0:cfg.maxStops
    idx = find(E.m==m & ~E.feasible);
    if ~isempty(idx), [~,j] = min(E.tot(idx)); sel(end+1) = idx(j); end %#ok<AGROW>
end
sel = unique(sel, 'stable');
S = numel(sel);
% ---- uncertain inputs (drawn once, shared by every strategy) -------------
P = F.Pboot; row = randi(size(P,1), D, 1); p = P(row,:);
par.c0 = p(:,1); par.k = p(:,2); par.a1 = p(:,3); par.a2 = p(:,4); par.a3 = p(:,5); par.cl = p(:,6);
fplSD   = sqrt(F.fplSE^2 + (cfg.fplRelSD*F.fpl)^2);
par.fpl = max(F.fpl + fplSD*randn(D,1), 0.2*F.fpl);
nu = max(F.pit.n - 1, 3);
td = randn(D,1) ./ sqrt(sum(randn(D,nu).^2, 2)/nu);          % Student-t
par.pitLoss = max(F.pit.mean + F.pit.sd*td, 0.3*F.pit.mean);
noise   = F.sigma*randn(D,N);
traffic = (rand(D,N) < cfg.pTrafficLap) .* (-cfg.trafficMean*log(rand(D,N)));
isSC    = rand(D,1) < cfg.pSC;
scLen   = randi(cfg.scLenRange, D, 1);
scStart = randi([2 max(2, N - cfg.scLenRange(2) - 1)], D, 1);
scStart(~isSC) = Inf;
opts = simOpts(F, cfg); opts.Nplan = N;
opts.noise = noise + traffic;
opts.sc = struct('start',scStart,'len',scLen,'factor',cfg.scFactor,'pitFactor',cfg.scPitFactor);
T = zeros(D,S); dry = false(D,S);
for s = 1:S
    v = E.stops(sel(s),:); v = v(~isnan(v)); if isempty(v), v = zeros(1,0); end
    o_ = opts; o_.save = E.save(sel(s)); o_.saveCost = cfg.fuelSaveCost;
    r = evalStrategies(par, v, N, o_);
    T(:,s) = r.tot + cfg.failPenaltySec*r.dry;  dry(:,s) = r.dry;
end
% ---- statistics -------------------------------------------------------------
viable = E.feasible(sel(:));
vi = find(viable); if isempty(vi), vi = 1:S; end          % regret/win are measured against VIABLE strategies only
[mn, iwv] = min(T(:,vi), [], 2);
reg = T - mn;                                              % negative regret = a rejected strategy that would have been faster
MC.sel = sel; MC.names = cell(1,S); MC.viable = viable;
for s = 1:S, MC.names{s} = stopLabel(E.stops(sel(s),:)); end
MC.T = T; MC.mean = mean(T)'; MC.std = std(T)';
MC.p10 = zeros(S,1); MC.p90 = zeros(S,1); MC.regP90 = zeros(S,1);
for s = 1:S
    MC.p10(s) = qtile(T(:,s), 0.10); MC.p90(s) = qtile(T(:,s), 0.90); MC.regP90(s) = qtile(reg(:,s), 0.90);
end
MC.win = zeros(S,1); MC.win(vi) = histc(iwv, 1:numel(vi))/D;
MC.regMean = mean(reg)'; MC.fail = mean(dry)';
% ---- convergence of the gap between the two best viable strategies (by mean) -------
[~,ord] = sort(MC.mean(vi)); a = vi(ord(1)); b = vi(ord(min(2,numel(vi))));
dif = T(:,a) - T(:,b);
MC.pair = [a b]; MC.conv = cumsum(dif)./(1:D)'; MC.se = std(dif)/sqrt(D);
% ---- sensitivity: Spearman correlation of the gap with each input ----------
X = [par.k par.a1 par.a3 par.cl par.fpl par.pitLoss isSC scLen.*isSC sum(traffic,2)];
MC.sensNames = {'fuel effect k','tyre slope a1','post-cliff slope a3','cliff lap','fuel per lap','pit loss','safety car','SC length','traffic'};
MC.sens = zeros(1, size(X,2));
for j = 1:size(X,2), MC.sens(j) = spearmanCorr(X(:,j), dif); end
MC.N = N;
end

function r = spearmanCorr(x, y)
rx = rankVec(x); ry = rankVec(y);
rx = rx - mean(rx); ry = ry - mean(ry);
d = sqrt(sum(rx.^2)*sum(ry.^2));
if d < 1e-12, r = 0; else, r = sum(rx.*ry)/d; end
end
function r = rankVec(x)
[~,i] = sort(x); r = zeros(size(x)); r(i) = 1:numel(x);
end
