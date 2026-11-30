% RUNSTRATEGYTOOL  Pit strategy tool for the Formula Student Sim Race Series (Engineering Challenge 1).
%
%   1. Set the files and edit defaultConfig.m (tank size, refuel rules, mandatory stops, ...).
%   2. Run this script.  Use DEMO = true first to check the pipeline on synthetic data.
%
%   Pipeline: load telemetry -> lap table -> classify push/race/managing -> fit fuel + tyre
%   model -> measure pit loss -> enumerate every strategy -> Monte Carlo -> report + plots.
clear; clc; close all;
addpath(fileparts(mfilename('fullpath')));
DEMO  = true;
files = {'lap_data.csv'};         % one or more exports (each treated as a new run)
cfg   = defaultConfig();

if DEMO
    truth = makeDemoTelemetry(fullfile(tempdir,'demo_telemetry.tsv'));
    files = {fullfile(tempdir,'demo_telemetry.tsv')};
    cfg.tankCapacity = 40;
end

% ---- USER OVERRIDES (applied after DEMO so they always win on real data) ------------
cfg.tankCapacity = 38;     % L, real tank limit
cfg.rejectExtrap = false;  % never veto a strategy just because the tyre age exceeds the laps tested
% cfg.fplOverride = 2.7;   % L/lap: uncomment to force fuel use (e.g. 30 L / 11 laps)

% ---- load (several files are stacked; lap indices are offset so each file is its own run)
D = [];
for k = 1:numel(files)
    d = loadTelemetry(files{k}, requiredChannels(cfg));
    d.lapIndex = d.lapIndex + 1000*(k-1);
    if isempty(D), D = d;
    else
        f = fieldnames(d);
        for q = 1:numel(f), if ~strcmp(f{q},'trackLength'), D.(f{q}) = [D.(f{q}); d.(f{q})]; end, end
    end
end
rng(cfg.seed);
L = buildLapTable(D, cfg);
[L, ident] = classifyLaps(L, cfg);
diagnoseLaps(L);
pt = pitStopTable(L);
fprintf('\nPit visits found in the telemetry:\n'); fprintf('  %s\n', pt{:});
F = fitModels(L, ident, cfg);

% ---- data summary -------------------------------------------------------------------------
fprintf('Laps in export: %d | push %d | race pace %d | managing %d | excluded %d\n', numel(L.lapIndex), ...
    nnz(L.class==1), nnz(L.class==2), nnz(L.class==3), nnz(L.class==0));
for c = 1:8, n = nnz(L.reason==c); if n, fprintf('   excluded (%s): %d\n', L.reasonNames{c+1}, n); end, end
fprintf('Tyre sets: %d | fuel range %.1f L | fuel/age VIF %.1f | fuel effect identified: %d\n', ident.nSets, ident.fuelRange, ident.vif, ident.fuelOK);
fprintf('Model: %s | base %.2f s | k %.4f s/kg | tyre a1 %.4f a2 %.4f a3 %.4f cliff %.0f | sigma %.3f s\n', F.type, F.p, F.sigma);
fprintf('Fuel use %.3f L/lap (+/- %.3f) | fixed pit loss %.1f s (+ pitPerLitre x litres; sd %.1f, n=%d)\n', F.fpl, F.fplSE, F.pit.mean, F.pit.sd, F.pit.n);
for i = 1:numel(F.warnings), fprintf('WARNING: %s\n', F.warnings{i}); end
if DEMO
    fprintf('\nDEMO truth: base %.1f, k %.3f, a1 %.2f, cliff %d, a3 %.2f, fuel/lap %.2f, pit loss ~%.1f s\n', ...
        truth.c0, truth.k, truth.a1, truth.cliff, truth.a3, truth.fpl, truth.pit+2.5);
end

fprintf('Tyre age: max in fitted laps %d | max observed on any clean lap %d (extrapolation guard uses the latter)\n', F.maxAgeFit, F.maxAge);

% ---- strategies -----------------------------------------------------------------------
E = cell(1,numel(cfg.raceMinutes)); MC = E;
for r = 1:numel(cfg.raceMinutes)
    E{r}  = enumerateStrategies(F, cfg, 60*cfg.raceMinutes(r));
    MC{r} = runMonteCarlo(F, E{r}, cfg);
    reportRace(F, E{r}, MC{r}, cfg);
end
useGUI = true;                       % one tabbed window; set false for the old multi-figure plots
if useGUI, strategyGUI(L, F, E, MC, cfg, ident); else, plotResults(L, F, E, MC, cfg); end
save('strategy_results.mat','cfg','L','F','E','MC');
