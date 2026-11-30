function R = evalStrategies(par, B, N, opts)
% EVALSTRATEGIES  Lap-by-lap race simulation, vectorised.
%   par  : struct of column vectors (1x1 for nominal, Dx1 for Monte Carlo draws)
%          c0 k a1 a2 a3 cl fpl pitLoss
%   B    : S x m matrix of stop laps (stop at the END of that lap). zeros(1,0) = no stop
%   N    : laps simulated
%   opts : rho, margin, refuel, tyreChange, fplPlan, Nplan, pitPerLitre,
%          optional noise (Dx N), optional sc struct (start,len,factor,pitFactor)
S = size(B,1); m = size(B,2); J = 1:N;
sv = 0; if isfield(opts,'save'), sv = opts.save; end       % fractional fuel saving (0.03 = 3%)
saveCost = 0; if isfield(opts,'saveCost'), saveCost = opts.saveCost; end
Nplan = N; if isfield(opts,'Nplan'), Nplan = opts.Nplan; end
SF = false(S,N);
for q = 1:m, SF(sub2ind([S N], (1:S)', B(:,q))) = true; end
prev = zeros(S,N);
if N > 1, prev(:,2:N) = SF(:,1:N-1) .* repmat(1:N-1, S, 1); end
stintStart = cummax(prev, 2);                       % lap number before the stint began
if opts.tyreChange, tyreStart = stintStart; else, tyreStart = zeros(S,N); end
Jm  = repmat(J, S, 1);
age = Jm - tyreStart;
nxt = Jm; nxt(~SF) = Inf;
endLap = fliplr(cummin(fliplr(nxt), 2));
endLap(isinf(endLap)) = Nplan;
if opts.refuel
    Lst = endLap - stintStart;
    Fload = (opts.fplPlan*(1-sv) + opts.marginPerLap)*Lst + opts.margin;   % fuel loaded for each stint
    usedBefore = Jm - 1 - stintStart;
else
    Fload = ((opts.fplPlan*(1-sv) + opts.marginPerLap)*Nplan + opts.margin)*ones(S,N);
    usedBefore = Jm - 1;
end
fuelMean = Fload - par.fpl.*(1-sv).*(usedBefore + 0.5);
dry = any((Fload - par.fpl.*(1-sv).*(usedBefore + 1)) < -1e-9, 2);
fuelMean = max(fuelMean, 0);
t = par.c0 + par.k.*opts.rho.*fuelMean + par.a1.*age + par.a2.*age.^2 + par.a3.*max(age - par.cl, 0);
t = t + saveCost*100*sv;                                  % lap-time cost of saving fuel
if isfield(opts,'noise') && ~isempty(opts.noise), t = t + opts.noise; end
pl = par.pitLoss .* SF;
if ~opts.tyreChange && isfield(opts,'tyreTime'), pl = max(pl - opts.tyreTime*SF, 0); end   % fuel-only stop: no tyre time
if opts.refuel && opts.pitPerLitre ~= 0
    Fnext = [Fload(:,2:N) zeros(S,1)];
    pl = pl + opts.pitPerLitre .* SF .* Fnext;
end
if isfield(opts,'sc') && ~isempty(opts.sc)
    sc = opts.sc;
    scm = (J >= sc.start) & (J < sc.start + sc.len);   % Dx N
    t  = t .* (1 + scm.*(sc.factor - 1));
    pl = pl .* (1 - scm.*(1 - sc.pitFactor));
end
t = t + pl;
R.tot = sum(t, 2);
R.dry = dry;
R.maxLoad = max(Fload, [], 2);
R.maxAge  = max(age, [], 2);
if isfield(opts,'wantLaps') && opts.wantLaps, R.lap = t; R.fuelLap = fuelMean; R.age = age; end
end
