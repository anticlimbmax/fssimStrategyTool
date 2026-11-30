function strategyGUI(L, F, E, MC, cfg, ident)
% STRATEGYGUI  One window, tabs: Overview | Data & model | one tab per race length.
% Every race tab shows the strategy table, the lap-by-lap plan of the recommended strategy,
% the Monte Carlo robustness chart and a plain-English explanation (incl. any fuel saving needed).
fig  = uifigure('Name','Pit Strategy Tool','Position',[40 40 1280 800]);
root = uigridlayout(fig,[1 1],'Padding',[4 4 4 4]);
tg   = uitabgroup(root);
buildOverview(uitab(tg,'Title','Overview'), F, E, MC, cfg);
buildData(uitab(tg,'Title','Data & model'), L, F, cfg, ident);
for r = 1:numel(E)
    buildRace(uitab(tg,'Title',sprintf('%d min race', round(E{r}.Tsec/60))), F, E{r}, MC{r}, cfg);
end
end

% =====================================================================================
function buildOverview(tab, F, E, MC, cfg) %#ok<INUSL>
g = uigridlayout(tab,[2 1],'RowHeight',{170,'1x'});
nR = numel(E); D = cell(nR,9);
for r = 1:nR
    e = E{r}; i = e.bestIdx;
    [j2, gap2] = runnerUp(e);
    D(r,:) = {sprintf('%d min',round(e.Tsec/60)), e.N, stopLabel(e.stops(i,:)), fmtTime(e.tot(i)), ...
        saveShort(e.save(i)), sprintf('%.1f',e.maxLoad(i)), e.maxAge(i), runnerLabel(e,j2), gap2};
end
t = uitable(g,'Data',D,'ColumnName',{'Race','Laps','Recommended strategy','Race time','Fuel saving needed', ...
    'Max fuel load (L)','Max tyre age','Best alternative','Alternative is slower by'}, ...
    'ColumnWidth',{70,50,230,80,120,110,95,260,140},'RowName',[]);
t.Layout.Row = 1;
lines = {'HOW TO READ THIS TOOL', ...
 '', ...
 '* "Recommended strategy" is the fastest option that fits the tank, tyre-age and stop rules, using the model fitted to your practice data.', ...
 '* "Fuel saving needed" = the driver must use that % LESS fuel per lap than in practice (lift and coast, short shifting) for the plan to fit in the tank. "none" means no saving is needed.', ...
 sprintf('* The tool allows up to %.0f%% saving and assumes each 1%% costs %.2f s per lap (cfg.fuelSaveCost). Measure this in the sim: it directly sets how good the no-stop options are.', cfg.maxFuelSavePct, cfg.fuelSaveCost), ...
 '* "Best alternative" is the fastest viable strategy with a different number of stops, so you can see how close the call is.', ...
 '* Open a race tab for the full strategy table, the lap-by-lap plan, why other strategies were rejected and how robust the answer is.', ...
 '* "Data & model" shows which laps were used, the tyre/fuel model and any warnings about weak data.'};
ta = uitextarea(g,'Value',lines,'Editable','off','FontSize',13);
ta.Layout.Row = 2;
end

function [j, gap] = runnerUp(e)
j = []; gap = NaN; i = e.bestIdx; best = Inf;
for m = 0:max(e.m)
    if m == e.m(i), continue; end
    idx = find(e.m==m & e.feasible); if isempty(idx), continue; end
    [t,k] = min(e.tot(idx)); if t < best, best = t; j = idx(k); end
end
if ~isempty(j), gap = round(best - e.tot(i), 1); end
end

function s = runnerLabel(e, j)
if isempty(j), s = '-'; else, s = [stopLabel(e.stops(j,:)) saveSuffix(e.save(j))]; end
end

function s = saveShort(sv)
if sv > 0, s = sprintf('%.0f%%', 100*sv); else, s = 'none'; end
end

function s = saveSuffix(sv)
if sv > 0, s = sprintf(' (%.0f%% saving)', 100*sv); else, s = ''; end
end

% =====================================================================================
function buildData(tab, L, F, cfg, ident)
g = uigridlayout(tab,[2 2],'RowHeight',{'1x',210});
ax1 = uiaxes(g); ax1.Layout.Row = 1; ax1.Layout.Column = 1;
ax2 = uiaxes(g); ax2.Layout.Row = 1; ax2.Layout.Column = 2;
cl = {[0.5 0.5 0.5],[0.85 0.2 0.1],[0.1 0.4 0.85],[0.9 0.6 0.1]};
lbl = {'excluded','push','race pace','managing'};
hold(ax1,'on'); grid(ax1,'on');
for c = 0:3
    m = L.class == c; if ~any(m), continue; end
    plot(ax1, L.lapIndex(m), L.lapTime(m), 'o', 'MarkerFaceColor', cl{c+1}, 'MarkerEdgeColor','k', 'DisplayName', lbl{c+1});
end
ok = L.class > 0;
if any(ok), ylim(ax1, [min(L.lapTime(ok))-2, max(L.lapTime(ok))+4]); end
xlabel(ax1,'Lap (session order)'); ylabel(ax1,'Lap time (s)');
title(ax1,'Which laps the model used (pit laps are off-scale)'); legend(ax1,'Location','best');

hold(ax2,'on'); grid(ax2,'on');
a = linspace(0, max(F.age)+3, 80); lo = nan(size(a)); hi = lo;
mid = F.p(1) + tyreEffect(F.p, a);
for i = 1:numel(a)
    gq = F.Pboot(:,1) + F.Pboot(:,3)*a(i) + F.Pboot(:,4)*a(i)^2 + F.Pboot(:,5).*max(a(i)-F.Pboot(:,6),0);
    lo(i) = qtile(gq,0.05); hi(i) = qtile(gq,0.95);
end
patch(ax2,[a fliplr(a)],[lo fliplr(hi)],[0.8 0.85 1],'EdgeColor','none','FaceAlpha',0.5,'DisplayName','90% band');
plot(ax2, F.age, F.tcorr, 'ko', 'MarkerFaceColor',[0.1 0.4 0.85], 'DisplayName','fuel-corrected laps');
plot(ax2, a, mid, 'r-', 'LineWidth',2, 'DisplayName', ['fit: ' F.type]);
yl = [min(F.tcorr)-3, max(F.tcorr)+3]; ylim(ax2, yl);
xlabel(ax2,'Tyre age (laps on set)'); ylabel(ax2,'Lap time at zero fuel (s)');
title(ax2, sprintf('Tyre model (%s): %.3f s/lap now, fuel effect k = %.3f s/kg', F.type, F.p(3), F.p(2))); legend(ax2,'Location','northwest');

nEx = nnz(L.class==0);
lines = {sprintf('Laps in export %d | push %d | race pace %d | managing %d | excluded %d', numel(L.lapIndex), nnz(L.class==1), nnz(L.class==2), nnz(L.class==3), nEx)};
for c = 1:8
    n = nnz(L.reason==c); if n, lines{end+1} = sprintf('    excluded because of "%s": %d', L.reasonNames{c+1}, n); end %#ok<AGROW>
end
lines{end+1} = sprintf('Tyre sets %d | fuel range %.1f L | fuel/age VIF %.1f | tyre age tested up to %d laps', ident.nSets, ident.fuelRange, ident.vif, F.maxAge);
lines{end+1} = sprintf('Model %s: base %.2f s | fuel k %.4f s/kg | tyre a1 %.4f, a2 %.4f, a3 %.4f, cliff %.0f | noise sigma %.3f s', F.type, F.p, F.sigma);
lines{end+1} = sprintf('Fuel use %.3f L/lap | fixed pit loss %.1f s (sd %.1f, from %d stop(s)) | tank %.0f L', F.fpl, F.pit.mean, F.pit.sd, F.pit.n, cfg.tankCapacity);
pt = pitStopTable(L); for i = 1:numel(pt), lines{end+1} = pt{i}; end %#ok<AGROW>
lines{end+1} = sprintf('Pit model: %.0f s fixed (lane + tyres) + %.2f s per litre added. Measured stop(s) used: %d.', F.pit.mean, cfg.pitPerLitre, F.pit.n);
for i = 1:numel(F.warnings), lines{end+1} = ['WARNING: ' F.warnings{i}]; end %#ok<AGROW>
ta = uitextarea(g,'Value',lines,'Editable','off','FontSize',12);
ta.Layout.Row = 2; ta.Layout.Column = [1 2];
end

% =====================================================================================
function buildRace(tab, F, E, MC, cfg)
% One race tab. Pick any strategy from the drop-down or the table, or type your own plan
% (stop laps, fuel saving %, tyre change yes/no, extra fuel) and press Apply.
fig = ancestor(tab,'figure');
N = E.N; laps = 1:N;
g = uigridlayout(tab,[4 4],'RowHeight',{62,165,'1x',190},'ColumnWidth',{'1x','1x','1x','1x'});
[D, st] = raceRows(F, E, MC, cfg);

% ---- plan selector -------------------------------------------------------------------
pnl = uipanel(g,'Title','Plan selector / what-if'); pnl.Layout.Row = 1; pnl.Layout.Column = [1 4];
pg  = uigridlayout(pnl,[1 10],'ColumnWidth',{250,115,110,90,70,170,85,60,70,70},'Padding',[6 2 6 2]);
labels = cell(1,numel(st)+1);
for q = 1:numel(st), labels{q} = [D{q,2} ': ' D{q,1}]; end
labels{end} = 'Custom plan';
dd  = uidropdown(pg,'Items',labels,'ItemsData',[st 0],'Value',E.bestIdx,'ValueChangedFcn',@(~,~) onPick());
uilabel(pg,'Text','Stops (end of lap):','HorizontalAlignment','right');
ef  = uieditfield(pg,'text','Tooltip','Lap numbers, e.g.  9   or   5, 12   (empty = no stop)');
uilabel(pg,'Text','Fuel saving %:','HorizontalAlignment','right');
nf  = uieditfield(pg,'numeric','Limits',[0 30],'Value',0);
ck  = uicheckbox(pg,'Text','New tyres at each stop','Value',true);
uilabel(pg,'Text','Extra fuel (L):','HorizontalAlignment','right');
xf  = uieditfield(pg,'numeric','Limits',[0 20],'Value',0);
uibutton(pg,'Text','Apply','ButtonPushedFcn',@(~,~) onApply());
uibutton(pg,'Text','Reset','ButtonPushedFcn',@(~,~) onReset());

% ---- table ------------------------------------------------------------------------------
t = uitable(g,'Data',D,'ColumnName',{'Strategy','Status','Race time','Slower by (s)','Fuel saving','Max fuel (L)', ...
    'Max tyre age','MC mean regret (s)','MC P(fastest)','Note'}, ...
    'ColumnWidth',{190,100,75,85,85,80,85,110,100,'auto'},'RowName',[], ...
    'CellSelectionCallback',@(~,ev) onTable(ev));
t.Layout.Row = 2; t.Layout.Column = [1 4];

% ---- axes ---------------------------------------------------------------------------------
ax1 = uiaxes(g); ax1.Layout.Row = 3; ax1.Layout.Column = 1;
ax2 = uiaxes(g); ax2.Layout.Row = 3; ax2.Layout.Column = 2;
ax4 = uiaxes(g); ax4.Layout.Row = 3; ax4.Layout.Column = 3;
ax3 = uiaxes(g); ax3.Layout.Row = 3; ax3.Layout.Column = 4;
ta  = uitextarea(g,'Editable','off','FontSize',13); ta.Layout.Row = 4; ta.Layout.Column = [1 4];

% Monte Carlo robustness (fixed: it describes the enumerated strategies)
hold(ax3,'on'); grid(ax3,'on');
S = numel(MC.names); [~,ord] = sort(MC.regMean + 1e6*~MC.viable);
barh(ax3, 1:S, MC.regMean(ord)); plot(ax3, MC.regP90(ord), 1:S, 'r*');
nm = MC.names(ord); for q = 1:S, if ~MC.viable(ord(q)), nm{q} = [nm{q} ' [rejected]']; end, end
ax3.YTick = 1:S; ax3.YTickLabel = nm; ax3.YDir = 'reverse';
xlabel(ax3,'Regret (s): bar = mean, * = P90'); title(ax3,'Robustness (random races)');

loadPreset(E.bestIdx); render();

    % ================= callbacks (nested: share the controls above) =================
    function loadPreset(i)
        v = E.stops(i,:); v = v(~isnan(v));
        ef.Value = strjoin(arrayfun(@num2str, v, 'UniformOutput', false), ', ');
        nf.Value = round(100*E.save(i), 1); ck.Value = true; xf.Value = 0;
    end
    function onPick()
        if dd.Value > 0, loadPreset(dd.Value); render(); end
    end
    function onTable(ev)
        if isempty(ev.Indices), return; end
        i = st(ev.Indices(1,1)); dd.Value = i; loadPreset(i); render();
    end
    function onReset()
        dd.Value = E.bestIdx; loadPreset(E.bestIdx); render();
    end
    function onApply()
        v = str2double(regexp(ef.Value,'\d+','match'));
        if any(v < 1 | v > N-1) || numel(unique(v)) ~= numel(v)
            uialert(fig, sprintf('Stop laps must be distinct whole numbers from 1 to %d (a stop at the end of that lap).', N-1), 'Invalid stops');
            return;
        end
        dd.Value = 0; render();
    end
    function render()
        v = sort(str2double(regexp(ef.Value,'\d+','match'))); if isempty(v), v = zeros(1,0); end
        sv = nf.Value/100; tc = ck.Value; extra = xf.Value;
        par = nominalPar(F); o = simOpts(F,cfg,tc); o.Nplan = N; o.wantLaps = true;
        o.save = sv; o.saveCost = cfg.fuelSaveCost; o.margin = o.margin + extra;
        R = evalStrategies(par, v, N, o);
        lbl = stopLabel(v);

        cla(ax1); hold(ax1,'on'); grid(ax1,'on');
        plot(ax1, laps, R.lap, '-o','DisplayName','lap time');
        if ~isempty(v), plot(ax1, v, R.lap(v), 'rv','MarkerFaceColor','r','DisplayName','pit stop (incl. pit loss)'); end
        xlabel(ax1,'Lap'); ylabel(ax1,'Lap time (s)'); title(ax1,['Plan: ' lbl]); legend(ax1,'Location','best');
        if ~isempty(v), ylim(ax1,[min(R.lap)-1, min(max(R.lap), min(R.lap)+15)]); else, ylim(ax1,'auto'); end

        cla(ax2); hold(ax2,'on'); grid(ax2,'on');
        plot(ax2, laps, R.fuelLap(1,:), '-', 'LineWidth',2, 'DisplayName', sprintf('planned (%.0f%% saving)', 100*sv));
        if isempty(v) && sv > 0
            plot(ax2, laps, R.maxLoad - F.fpl*(laps-0.5), 'r--', 'LineWidth',1.5, 'DisplayName','same load, NO saving (runs dry)');
        end
        plot(ax2, [1 N], [cfg.tankCapacity cfg.tankCapacity], 'k:', 'DisplayName','tank limit');
        plot(ax2, [1 N], [0 0], 'k-', 'HandleVisibility','off');
        xlabel(ax2,'Lap'); ylabel(ax2,'Fuel in tank, mid-lap (L)'); title(ax2,'Fuel plan'); legend(ax2,'Location','best');

        cla(ax4); hold(ax4,'on'); grid(ax4,'on');
        plot(ax4, laps, R.age(1,:), '-s', 'DisplayName', 'tyre age');
        plot(ax4, [1 N], [F.maxAge F.maxAge], 'k:', 'DisplayName', 'oldest tyres seen in practice');
        xlabel(ax4,'Lap'); ylabel(ax4,'Laps on this set'); title(ax4,'Tyre age'); legend(ax4,'Location','northwest');

        i = E.bestIdx;
        if dd.Value == i
            ta.Value = explain(F, E, MC, cfg);
        else
            ta.Value = explainCustom(F, E, cfg, R, v, sv, tc, extra, N);
        end
    end
end

function lines = explainCustom(F, E, cfg, R, v, sv, tc, extra, N)
i = E.bestIdx; dt = R.tot(1) - E.tot(i);
lines = {};
if dt >= 0, cmp = sprintf('%.1f s SLOWER than', dt); else, cmp = sprintf('%.1f s FASTER than', -dt); end
lines{end+1} = sprintf('YOUR PLAN: %s%s. Predicted time %s over %d laps, %s the recommended %s.', stopLabel(v), saveSuffix(sv), ...
    fmtTime(R.tot(1)), N, cmp, stopLabel(E.stops(i,:)));
ok = true;
if R.maxLoad(1) > cfg.tankCapacity + 1e-9
    lines{end+1} = sprintf('NOT LEGAL: needs %.1f L loaded, tank is %.0f L (over by %.1f L). Add a stop, stop earlier, or raise the fuel saving.', R.maxLoad(1), cfg.tankCapacity, R.maxLoad(1)-cfg.tankCapacity);
    ok = false;
else
    lines{end+1} = sprintf('Fuel: peak load %.1f L fits the %.0f L tank%s.', R.maxLoad(1), cfg.tankCapacity, ...
        ternary(extra>0, sprintf(' (includes %.1f L extra)', extra), ''));
end
if sv > 0
    lines{end+1} = sprintf('Fuel saving: the driver must average %.2f L/lap instead of %.2f L/lap. Assumed cost %.1f s over the race.', ...
        F.fpl*(1-sv), F.fpl, 100*sv*cfg.fuelSaveCost*N);
    if sv*100 > cfg.maxFuelSavePct + 1e-9
        lines{end+1} = sprintf('CAUTION: %.0f%% is more than the %.0f%% the tool considers achievable (cfg.maxFuelSavePct).', 100*sv, cfg.maxFuelSavePct);
        ok = false;
    end
end
lines{end+1} = sprintf('Stops: %d, fixed pit loss about %.0f s each plus %.2f s per litre refuelled.', numel(v), F.pit.mean, cfg.pitPerLitre);
if ~tc && ~isempty(v)
    lines{end+1} = 'Tyres are NOT changed at the stops (fuel-only). The tool still charges the measured pit loss, which included a tyre change, so a real fuel-only stop would be a little quicker.';
end
lines{end+1} = sprintf('Tyres: oldest set reaches %d laps (practice covered %d, tyre wear about %.2f s per lap of age).', R.maxAge(1), F.maxAge, F.p(3));
if R.maxAge(1) > F.maxAge + cfg.extrapMargin
    lines{end+1} = 'CAUTION: the tyres run well past anything tested in practice, so this relies on extrapolating the tyre model.';
end
if ok, lines{end+1} = 'This plan satisfies the tank and fuel-saving limits.'; end
lines{end+1} = 'Note: the lap count is held at the recommended plan''s value. The result is deterministic (no traffic/safety-car randomness).';
end

function r = ternary(c, a, b)
if c, r = a; else, r = b; end
end

function [D, st] = raceRows(F, E, MC, cfg)
feas = find(E.feasible); [~,o] = sort(E.tot(feas)); sel = feas(o(1:min(6,numel(feas))))';
for m = 0:cfg.maxStops
    idx = find(E.m==m & E.feasible);  if ~isempty(idx), [~,j] = min(E.tot(idx)); sel(end+1) = idx(j); end %#ok<AGROW>
end
for m = 0:cfg.maxStops
    idx = find(E.m==m & ~E.feasible); if ~isempty(idx), [~,j] = min(E.tot(idx)); sel(end+1) = idx(j); end %#ok<AGROW>
end
sel = unique(sel,'stable');
[~,o] = sort(E.tot(sel) + 1e9*~E.feasible(sel)); sel = sel(o);
D = cell(numel(sel),10); st = sel;
for q = 1:numel(sel)
    i = sel(q);
    if i == E.bestIdx, status = 'RECOMMENDED'; elseif E.feasible(i), status = 'viable'; else, status = 'REJECTED'; end
    j = find(MC.sel == i, 1); reg = '-'; win = '-';
    if ~isempty(j), reg = sprintf('%.1f', MC.regMean(j)); win = sprintf('%.0f%%', 100*MC.win(j)); end
    if E.feasible(i)
        note = ''; if E.save(i) > 0, note = sprintf('needs %.0f%% fuel saving (lift and coast)', 100*E.save(i)); end
    else
        note = rejectReason(E, i, F, cfg);
    end
    D(q,:) = {stopLabel(E.stops(i,:)), status, fmtTime(E.tot(i)), sprintf('%.1f',E.tot(i)-E.best), saveShort(E.save(i)), ...
        sprintf('%.1f',E.maxLoad(i)), E.maxAge(i), reg, win, note};
end
end

function lines = explain(F, E, MC, cfg)
i = E.bestIdx; lines = {};
lines{end+1} = sprintf('RECOMMENDED: %s. Predicted race time %s over %d laps.', stopLabel(E.stops(i,:)), fmtTime(E.tot(i)), E.N);
if E.noFeasible, lines{end+1} = '!! No strategy met every constraint - this is the fastest one anyway.'; end
% ---- fuel ----
sv = E.save(i);
if sv > 0
    lines{end+1} = sprintf(['FUEL SAVING REQUIRED: %.0f%%. Practice fuel use is %.2f L/lap, but this plan only loads %.1f L (tank %.0f L). ' ...
        'The driver must average about %.2f L/lap (lift and coast, short shifting). Assumed cost %.1f s over the race (%.2f s per lap).'], ...
        100*sv, F.fpl, E.maxLoad(i), cfg.tankCapacity, F.fpl*(1-sv), 100*sv*cfg.fuelSaveCost*E.N, 100*sv*cfg.fuelSaveCost);
    if E.m(i) == 0
        lines{end+1} = sprintf('Fuel target: about %.1f L should remain after lap 3 and %.1f L after lap %d. If the gauge is behind, lift earlier; if well ahead, you can push.', ...
            E.maxLoad(i) - F.fpl*(1-sv)*3, E.maxLoad(i) - F.fpl*(1-sv)*(E.N-1), E.N-1);
    end
    if sv >= 0.8*cfg.maxFuelSavePct/100
        lines{end+1} = 'CAUTION: this needs nearly the maximum saving the tool allows, so there is very little fuel margin.';
    end
else
    lines{end+1} = sprintf('No fuel saving needed: peak load %.1f L fits the %.0f L tank.', E.maxLoad(i), cfg.tankCapacity);
end
% ---- pit cost ----
src = ''; if F.pit.assumed, src = ' (DEFAULT value - no complete stop was measured)'; else, src = sprintf(' (measured from %d stop(s))', F.pit.n); end
lines{end+1} = sprintf('Each pit stop costs about %.0f s fixed (pit lane at 80 km/h + tyre change) plus %.2f s per litre added%s. Tyre wear is about %.2f s per lap of tyre age.', F.pit.mean, cfg.pitPerLitre, src, F.p(3));
% ---- alternatives ----
for m = 0:cfg.maxStops
    idx = find(E.m==m & E.feasible); if isempty(idx) || m == E.m(i), continue; end
    [t,j] = min(E.tot(idx)); k = idx(j);
    lines{end+1} = sprintf('Alternative: best %s is %.1f s slower%s.', stopLabel(E.stops(k,:)), t-E.tot(i), saveSuffix(E.save(k))); %#ok<AGROW>
end
for m = 0:cfg.maxStops
    idx = find(E.m==m & ~E.feasible); if isempty(idx), continue; end
    [t,j] = min(E.tot(idx)); k = idx(j);
    lines{end+1} = sprintf('REJECTED: %s (would be %s) - %s.', stopLabel(E.stops(k,:)), fmtTime(t), rejectReason(E,k,F,cfg)); %#ok<AGROW>
end
% ---- robustness ----
j = find(MC.sel == i, 1);
if ~isempty(j)
    [~,kk] = max(abs(MC.sens));
    lines{end+1} = sprintf('Robustness: fastest in %.0f%% of %d random races (mean regret %.1f s, fuel-out risk %.1f%%). Biggest uncertainty between the top two: %s.', ...
        100*MC.win(j), cfg.nMC, MC.regMean(j), 100*MC.fail(j), MC.sensNames{kk});
    vi = find(MC.viable); [~,b] = min(MC.regMean(vi)); jb = vi(b);
    if MC.sel(jb) ~= i
        lines{end+1} = sprintf('NOTE: under random conditions %s has the lowest average regret - consider it if you want the safer call.', MC.names{jb});
    end
end
if E.maxAge(i) > F.maxAge + cfg.extrapMargin
    lines{end+1} = sprintf('CAUTION: tyres run to age %d laps but practice only covered %d. Confirm with a long run before trusting this.', E.maxAge(i), F.maxAge);
end
end
