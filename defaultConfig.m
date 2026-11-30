function cfg = defaultConfig()
% DEFAULTCONFIG  All tunable settings for the strategy tool in one place.
% Items marked CHECK must be set from the series regulations / sim setup screen.

% ---- Vehicle / rules --------------------------------------------------
cfg.fuelDensity   = 0.745;  % kg per litre (petrol)
cfg.tankCapacity  = 38;     % L   CHECK: max fuel the car can be loaded with
cfg.fplOverride   = [];    % L/lap  set a number (e.g. 2.7) to bypass the telemetry estimate of fuel use
cfg.maxFuelSavePct= 6;      % %   max lift-and-coast / lean saving the driver can sustain (0 = disabled)
cfg.fuelSaveCost  = 0.10;   % s per lap per 1% fuel saved  ASSUMPTION - measure it in the sim (see report)
cfg.fuelMargin    = 0.3;    % L   fixed fuel carried above the planned use in each stint
cfg.fuelRiskZ     = 1.64;   % extra fuel per lap = this x fuel-use uncertainty (2.33 ~ 1% chance of running dry)
cfg.allowRefuel   = true;   % CHECK: can fuel be added at a stop?
cfg.minStops      = 0;      % CHECK: mandatory number of stops
cfg.maxStops      = 3;      % largest number of stops to enumerate
cfg.minStintLaps  = 3;      % shortest stint considered sensible (laps)
cfg.pitLossDefault= 68;     % s   used ONLY if no stop was measured in practice
cfg.pitSDmin      = 0.7;    % s   floor on pit-loss spread (few stops are measured)
cfg.pitPerLitre   = 0.83;    % s/L extra stationary time per litre added (0 if unknown)
cfg.kFixedPerKg   = 0.035;  % s/kg  fuel-mass lap-time effect, used ONLY if the data cannot identify it
cfg.fplFallback   = 1.4;    % L/lap used ONLY if the fuel channel shows no consumption
cfg.pitTyreTime   = 28;     % s   stationary time added by a 4-tyre change (removed for fuel-only stops)
cfg.pitFuelTypical= 25;     % L   used only to split cfg.pitLossDefault when no stop was measured
cfg.raceMinutes   = [25 40 60];
% PIT TIMING (Lotus 2-Eleven, Slovakia Ring, AC): pit limiter 80 km/h, lane ~354 m, so pit-lane transit costs ~14 s
% on top of the time standing still. The one clean stop measured (31 L + 4 tyres) took ~54 s stationary, 68 s in total.
% pitPerLitre (0.83 s/L ~ 1.2 L/s) and pitTyreTime (28 s) are ESTIMATES - confirm them with the calibration stops
% described in the report, then edit them here.

% ---- Lap table / cleaning ---------------------------------------------
cfg.completeFrac  = 0.90;   % lap needs >= this fraction of distance bins
cfg.firstBinBins  = 10;     % first valid bin must start within this many bins of the line
cfg.excludeOffTrack= false;  % false = laps with tyres off track are kept in the analysis (the outlier test still removes gross slow laps)
cfg.tyresOutLimit = 4;      % laps with >= this many tyres off track are excluded
cfg.dropOutLaps   = true;   % exclude the first lap on each new tyre set
cfg.refuelMinL    = 0.3;    % L   a fuel increase bigger than this = refuel event
cfg.wearRangeMin  = 1e-3;   % wear channel must move more than this to be trusted
cfg.wearJumpFactor= 1;      % tyre change = wear moving against its trend by > this x typical per-lap change
cfg.pitMeansNewTyres = true;% fallback if wear channel is flat: every stop = new tyres
cfg.excludeFlags  = [];     % flag codes that void a lap (AC: 2 yellow, 3 black, 6 penalty). Empty = never exclude on flags.
cfg.excludeInvalid= false;  % true = drop every lap the sim marks invalid (cuts). Slow/odd laps are still caught by the outlier test
cfg.excludePenalty= false;  % true = drop laps with a penalty value > 0
cfg.excludeFlagsOld = [2 3 6]; % (unused, kept for reference) % AC flag codes that void a lap: 2 yellow, 3 black, 6 penalty (1 = blue is NOT excluded)
cfg.latChannel    = 'gforce_X';   % lateral g channel (CHECK axis in your export)

% ---- Push / race-pace / managing classification -----------------------
cfg.outlierPct    = 7;      % % slower than model = traffic/mistake, excluded
cfg.pushPct       = 0.5;    % % within this of best = push candidate
cfg.racePct       = 4;      % % within this = race pace
cfg.pushEmin      = 0.75;   % effort index needed for "push" (above-typical throttle/brake/lateral g)
cfg.manageEmax    = -3;     % effort index below this = managing / saving
cfg.classIters    = 2;      % refit/reclassify passes
cfg.fuelRangeMinL = 2;      % L   fuel must vary at least this much to fit k
cfg.kPriorSD      = 0.015;  % s/kg  how far k may stray from cfg.kFixedPerKg when the data are not informative
cfg.kPriorSigma   = 0.3;    % s    typical lap-time noise (sets prior weight = sigma/priorSD)
cfg.vifMax        = 8;      % fuel/age collinearity limit

% ---- Fitting / uncertainty -------------------------------------------
cfg.nBoot         = 500;    % bootstrap refits for parameter uncertainty
cfg.extrapMargin  = 2;      % laps beyond the tested tyre age that are still allowed
cfg.rejectExtrap  = false; % false = long stints are allowed but flagged in the report (the model extrapolates)
cfg.maxCombos     = 150000; % thin the stop-lap grid if more combinations than this

% ---- Monte Carlo -----------------------------------------------------
cfg.nMC           = 5000;
cfg.seed          = 1;
cfg.fplRelSD      = 0.02;   % race-day fuel-use variation (relative)
cfg.pTrafficLap   = 0.03;   % ASSUMPTION: chance per lap of losing time in traffic
cfg.trafficMean   = 0.6;    % ASSUMPTION: mean traffic loss (s)
cfg.pSC           = 0.25;   % ASSUMPTION: chance of a safety car / FCY in the race
cfg.scLenRange    = [3 5];  % ASSUMPTION: neutralised laps
cfg.scFactor      = 1.6;    % ASSUMPTION: lap-time multiplier under neutralisation
cfg.scPitFactor   = 0.4;    % ASSUMPTION: pit loss multiplier if you stop under it
cfg.failPenaltySec= 600;    % penalty added when a strategy runs out of fuel
cfg.topK          = 6;      % strategies carried into the Monte Carlo
end
