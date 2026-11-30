function E = enumerateStrategies(F, cfg, Tsec)
% ENUMERATESTRATEGIES  Exhaustive search of every stop-lap combination (0..maxStops)
% for a timed race of Tsec seconds. The race ends on the first lap completed after the
% time expires, so the lap count N is found from the fastest strategy (iterated).
par = nominalPar(F);  opts = simOpts(F, cfg);
t0  = par.c0 + par.k*cfg.fuelDensity*10 + tyreEffect(F.p, 4);
N   = max(3, ceil(Tsec/t0));
E = [];
for it = 1:6
    E = enumerateAtN(F, cfg, par, opts, N);
    i = E.bestIdx;
    o2 = opts; o2.Nplan = N; o2.wantLaps = true; o2.save = E.save(i); o2.saveCost = cfg.fuelSaveCost;
    r = evalStrategies(par, stopsRow(E.stops(i,:)), N+4, o2);
    Nflag = find(cumsum(r.lap) >= Tsec, 1);
    if isempty(Nflag), Nflag = N + 4; end
    if Nflag == N, break; end
    N = Nflag;
end
if E.N ~= N, E = enumerateAtN(F, cfg, par, opts, N); end
E.Tsec = Tsec;
end

function E = enumerateAtN(F, cfg, par, opts, N)
mMax = cfg.maxStops; chunk = 5000;
allStops = []; allM = []; allT = []; allLoad = []; allAge = []; allSave = [];
for m = 0:mMax
    if m == 0
        B = zeros(1,0);
    else
        cand = 1:(N-1);
        step = 1;
        while nchoosek(numel(1:step:(N-1)), m) > cfg.maxCombos, step = step + 1; end
        cand = 1:step:(N-1);
        if numel(cand) < m, continue; end
        B = nchoosek(cand, m);
        ok = B(:,1) >= cfg.minStintLaps & (N - B(:,m)) >= cfg.minStintLaps;
        if m > 1, ok = ok & all(diff(B,1,2) >= cfg.minStintLaps, 2); end
        B = B(ok,:);
    end
    if size(B,1) == 0, continue; end
    for s = 1:chunk:size(B,1)
        Bc = B(s:min(s+chunk-1,end),:);
        o2 = opts; o2.Nplan = N; o2.save = 0; o2.saveCost = cfg.fuelSaveCost;
        r = evalStrategies(par, Bc, N, o2);
        sv = zeros(size(Bc,1),1);
        for lev = 0.01:0.01:cfg.maxFuelSavePct/100      % smallest saving that makes an over-tank plan fit
            need = r.maxLoad > cfg.tankCapacity + 1e-9;
            if ~any(need), break; end
            o3 = o2; o3.save = lev; r3 = evalStrategies(par, Bc(need,:), N, o3);
            ok = r3.maxLoad <= cfg.tankCapacity + 1e-9; idx = find(need);
            r.tot(idx(ok)) = r3.tot(ok); r.maxLoad(idx(ok)) = r3.maxLoad(ok); r.maxAge(idx(ok)) = r3.maxAge(ok);
            sv(idx(ok)) = lev;
        end
        pad = nan(size(Bc,1), mMax); pad(:,1:m) = Bc;
        allStops = [allStops; pad]; allM = [allM; m*ones(size(Bc,1),1)]; %#ok<AGROW>
        allT = [allT; r.tot]; allLoad = [allLoad; r.maxLoad]; allAge = [allAge; r.maxAge]; allSave = [allSave; sv]; %#ok<AGROW>
    end
end
E.N = N; E.stops = allStops; E.m = allM; E.tot = allT; E.maxLoad = allLoad; E.maxAge = allAge; E.save = allSave;
% constraint flags
E.fTank   = allLoad > cfg.tankCapacity + 1e-9;
E.fExtrap = cfg.rejectExtrap & (allAge > F.maxAge + cfg.extrapMargin);
E.fMinStop= allM < cfg.minStops;
E.feasible= ~(E.fTank | E.fExtrap | E.fMinStop);
if ~any(E.feasible)
    E.bestIdx = find(E.tot == min(E.tot), 1);
    E.noFeasible = true;
else
    tt = E.tot; tt(~E.feasible) = Inf;
    E.bestIdx = find(tt == min(tt), 1);
    E.noFeasible = false;
end
E.best = E.tot(E.bestIdx);
end

function B = stopsRow(v)
v = v(~isnan(v));
if isempty(v), B = zeros(1,0); else, B = v(:)'; end
end
