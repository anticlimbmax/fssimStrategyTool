function S = measurePitLoss(L, F, cfg)
% Pit loss per stop = (in-lap + out-lap time) - (what the model says those laps would have
% taken without a stop). It is split into
%     FIXED part  = pit-lane transit (80 km/h limiter) + tyre change      -> S.mean
%     FUEL part   = cfg.pitPerLitre x litres added                         -> added in evalStrategies
% so a stop that needs less fuel is correctly quicker than the one that was measured.
loss = []; fuel = []; hold = []; total = [];
for g = 1:max(L.pitGroup)
    rows = find(L.pitGroup == g);
    if numel(rows) < 2 || ~all(L.complete(rows)), continue; end
    pred = F.p(1) + F.p(2)*L.fuelKg(rows) + tyreEffect(F.p, L.age(rows));
    tot  = sum(L.lapTime(rows)) - sum(pred);
    fa   = sum(L.fuelAdded(rows));
    total(end+1) = tot; fuel(end+1) = fa; hold(end+1) = sum(L.stopTime(rows)); %#ok<AGROW>
    loss(end+1)  = tot - cfg.pitPerLitre*fa; %#ok<AGROW>
end
S.n = numel(loss); S.all = loss; S.fuel = fuel; S.hold = hold; S.total = total;
if S.n == 0
    S.mean = cfg.pitLossDefault - cfg.pitPerLitre*cfg.pitFuelTypical; S.sd = cfg.pitSDmin; S.assumed = true;
else
    S.mean = mean(loss); S.assumed = false;
    if S.n > 1, S.sd = max(std(loss), cfg.pitSDmin); else, S.sd = cfg.pitSDmin; end
end
end
