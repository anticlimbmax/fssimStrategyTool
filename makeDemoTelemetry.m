function truth = makeDemoTelemetry(fileOut)
% MAKEDEMOTELEMETRY  Writes a synthetic export in the same tab-separated, 1-row-per-bin
% format as your Assetto Corsa export, with KNOWN parameters so the tool can be validated.
% Demo plan: stint A (heavy fuel, 7 laps) -> stop -> stint B (low fuel, 6 laps, last 3
% lift-and-coast) -> stop -> stint C (long stint past the tyre cliff).
rng(7);
truth = struct('c0',116,'k',0.035,'a1',0.06,'cliff',11,'a3',0.30,'sigma',0.25,'fpl',1.35,'pit',24);
nb = 100; trackLen = 5922; rho = 0.745;
% lap plan: fuelStart(L), age, pit in/out flags, effort offset (s), effort wot
plan = zeros(0,6);
f = 32;  for a = 1:7,  plan(end+1,:) = [f a double(a==7) 0 double(a==3||a==4) double(a==1)]; f = f - truth.fpl; end
f = 12;  for a = 1:6,  plan(end+1,:) = [f a double(a==6) double(a==1) -double(a>=4) 0];       f = f - truth.fpl; end
f = 38;  for a = 1:15, plan(end+1,:) = [f a 0 double(a==1) 0 0];                              f = f - truth.fpl; end
nl = size(plan,1);
fid = fopen(fileOut,'w');
cols = {'carId','trackId','trackLength','lapIndex','binIndex','validBin','lap_distance','lap_time', ...
        'lap_time_invalid','pit_status','pit_limiter','flags_status','penalties','throttle','brake', ...
        'gforce_X','fuel','tyre_wear_0','tyre_wear_1','tyre_wear_2','tyre_wear_3','tyres_out'};
fprintf(fid, '%s\r\n', strjoin(cols, sprintf('\t')));
for i = 1:nl
    fs = plan(i,1); a = plan(i,2); pin = plan(i,3); pout = plan(i,4); eff = plan(i,5); part = plan(i,6);
    fmean = fs - truth.fpl/2;
    t = truth.c0 + truth.k*fmean*rho + truth.a1*a + truth.a3*max(a-truth.cliff,0) + truth.sigma*randn;
    if eff == 1,  t = t - 0.4; end
    if eff == -1, t = t + 1.5; end
    if a == 1,    t = t + 2.5; end                 % cold out-lap
    if pin,       t = t + truth.pit/2; end
    if pout,      t = t + truth.pit/2; end
    wear = 1 - 0.012*a;  if a > truth.cliff, wear = wear - 0.02*(a-truth.cliff); end
    for b = 0:nb-1
        v = 1; if part && b < 20, v = 0; end
        if v
            lt = t*(b+1)/nb; fuel = fs - truth.fpl*(b+1)/nb; wr = wear; dist = (b+0.5)*trackLen/nb;
            ps = (pin && b >= 90) || (pout && b < 10);
            thr = double(rand < 0.55 + 0.1*eff); br = 0.6*(rand < 0.15 + 0.03*eff); lat = (1.5 + 0.1*eff)*(rand-0.5)*2;
            fprintf(fid, 'demo\tdemo_ring\t%g\t%d\t%d\t1\t%g\t%g\t0\t%d\t%d\t0\t0\t%g\t%g\t%g\t%g\t%g\t%g\t%g\t%g\t0\r\n', ...
                trackLen, i-1, b, dist, lt, ps, ps, thr, br, lat, fuel, wr, wr, wr, wr);
        else
            fprintf(fid, 'demo\tdemo_ring\t%g\t%d\t%d\t0', trackLen, i-1, b);
            fprintf(fid, '%s\r\n', repmat(sprintf('\t-1'), 1, numel(cols)-6));
        end
    end
end
fclose(fid);
end
