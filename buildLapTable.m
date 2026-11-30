function L = buildLapTable(D, cfg)
% BUILDLAPTABLE  Collapse the 1-row-per-bin export into one row per lap, detect
% tyre sets / pit stops / refuels, and apply the hard exclusion rules.
valid = D.validBin == 1;
idx = unique(D.lapIndex(valid)); idx = idx(:);
n = numel(idx);
nb = max(D.binIndex) + 1;                         % bins per lap in this export
W  = (D.tyre_wear_0 + D.tyre_wear_1 + D.tyre_wear_2 + D.tyre_wear_3)/4;
z  = zeros(n,1);
L = struct('lapIndex',idx,'nBins',z,'lapTime',z,'tFirst',z,'fuelStart',z,'fuelEnd',z, ...
           'fuelMean',z,'wear',z,'pit',false(n,1),'tyresOut',z,'invalid',z,'flag',z, ...
           'penalty',z,'wot',z,'brakeMean',z,'latG',z,'fuelAdded',z,'stopTime',z,'wearReset',false(n,1));
for i = 1:n
    m  = valid & D.lapIndex == idx(i);
    r  = find(m);
    tt = D.lap_time(r);
    L.nBins(i)    = numel(r);
    L.lapTime(i)  = max(tt);
    L.tFirst(i)   = tt(1);
    L.fuelStart(i)= D.fuel(r(1));
    L.fuelEnd(i)  = D.fuel(r(end));
    L.fuelMean(i) = mean(D.fuel(r));
    L.wear(i)     = mean(W(r));
    L.pit(i)      = any(D.pit_status(r) > 0) || any(D.pit_limiter(r) > 0);
    L.tyresOut(i) = max(D.tyres_out(r));
    L.invalid(i)  = max(D.lap_time_invalid(r));
    L.flag(i)     = ~isempty(cfg.excludeFlags) && any(ismember(D.flags_status(r), cfg.excludeFlags));
    L.penalty(i)  = max(D.penalties(r));
    L.wot(i)      = mean(D.throttle(r) > 0.95);
    br = D.brake(r); br = br(br > 0.05);
    if ~isempty(br), L.brakeMean(i) = mean(br); end
    L.latG(i)     = qtile(abs(D.(cfg.latChannel)(r)), 0.95);
    dtm = diff(tt); L.stopTime(i) = sum(dtm(dtm > 1));            % time standing in the pit box (bins > 1 s apart)
    dfu = diff(D.fuel(r)); L.fuelAdded(i) = sum(dfu(dfu > 0.05)); % litres added during this lap
    wr_ = W(r); dwr = diff(wr_);
    L.wearReset(i) = max(wr_) > 0 && any(dwr < -0.5*max(wr_));   % wear dropped to ~0 = new tyres
end
L.fuelKg   = L.fuelMean * cfg.fuelDensity;
L.fuelUsed = L.fuelStart - L.fuelEnd;
L.complete = L.nBins >= cfg.completeFrac*nb & ...
             L.tFirst <= max(0.5, cfg.firstBinBins*L.lapTime/nb);   % lap must be recorded from the line

% ---- runs and pit groups ----------------------------------------------
gap = [false; diff(idx) ~= 1];                    % restart / new file
L.run = 1 + cumsum(gap);
grp = zeros(n,1); g = 0;
for i = 1:n
    if L.pit(i)
        if i == 1 || ~L.pit(i-1) || gap(i), g = g + 1; end
        grp(i) = g;
    end
end
L.pitGroup = grp;
L.refuel = [false; (L.fuelStart(2:end) - L.fuelEnd(1:end-1)) > cfg.refuelMinL];

% ---- tyre sets ---------------------------------------------------------
newSet = gap; newSet(1) = true;
rng_w = max(L.wear) - min(L.wear);
L.wearUsed = rng_w > cfg.wearRangeMin;
pitNear = false(n,1); pitNear(2:end) = L.pit(2:end) | L.pit(1:end-1);   % tyres can only change in the pits
if L.wearUsed
    dW  = diff(L.wear);
    np_ = ~pitNear(2:end);
    if any(np_), ref = dW(np_); else, ref = dW; end
    s   = sign(median(ref));
    thr = max(cfg.wearJumpFactor*median(abs(ref)), 0.02*rng_w);
    if s == 0, jump = abs(dW) > thr; else jump = (-s*dW) > thr; end
    newSet(2:end) = newSet(2:end) | (jump(:) & pitNear(2:end));   % wear reset AND a pit stop
elseif cfg.pitMeansNewTyres
    for k = 1:max(grp)
        rows = find(grp == k); newSet(rows(end)) = true;
    end
end
L.tyreSet = cumsum(newSet);
age = zeros(n,1);
for i = 1:n
    if newSet(i), age(i) = 1; else age(i) = age(i-1) + 1; end
end
L.age = age;

% ---- hard exclusions (first matching reason wins) ---------------------
reason = zeros(n,1);
reason(reason==0 & ~L.complete)                         = 1;
reason(reason==0 & L.pit)                               = 2;
if cfg.dropOutLaps, reason(reason==0 & L.age==1)        = 3; end
if cfg.excludeInvalid, reason(reason==0 & L.invalid > 0) = 4; end
if cfg.excludeOffTrack, reason(reason==0 & L.tyresOut >= cfg.tyresOutLimit) = 5; end
reason(reason==0 & L.flag)                              = 6;
if cfg.excludePenalty, reason(reason==0 & L.penalty > 0) = 7; end
L.reason = reason;
L.reasonNames = {'ok','incomplete lap','pit lane','out-lap (first lap on tyres)', ...
                 'invalid lap','off track','yellow flag','penalty', ...
                 'outlier (traffic/mistake)'};

% ---- effort index (robust z-scores over eligible laps) -----------------
el = reason == 0;
E = zeros(n,1); cnt = 0;
for v = {L.wot, L.brakeMean, L.latG}
    x = v{1};
    med = median(x(el)); sc = 1.4826*median(abs(x(el) - med));
    if sc > 1e-9, E = E + (x - med)/sc; cnt = cnt + 1; end
end
if cnt > 0, E = E/cnt; end
L.effort = E;
end
