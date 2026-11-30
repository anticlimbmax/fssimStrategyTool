function reportRace(F, E, MC, cfg)
% Print the strategy summary for one race length.
fprintf('\n==================== %d-minute race  (%d laps at the flag) ====================\n', round(E.Tsec/60), E.N);
if E.noFeasible, fprintf('!! No strategy satisfies the constraints - showing the fastest anyway.\n'); end
[~, o] = sort(E.tot + 1e9*~E.feasible);
nShow = min(8, nnz(E.feasible)); if nShow == 0, nShow = 5; end
fprintf('\nTop viable strategies (deterministic, nominal parameters)\n');
fprintf('  %-34s %-11s %-8s %-9s %s\n','Strategy','Race time','Gap (s)','Max fuel','Max tyre age');
for j = 1:nShow
    i = o(j);
    fprintf('  %-34s %-11s %-8.1f %-9.1f %d%s\n', stopLabel(E.stops(i,:)), fmtTime(E.tot(i)), E.tot(i)-E.best, E.maxLoad(i), E.maxAge(i), ternary(E.save(i)>0, sprintf('   [needs %.0f%% fuel saving]', 100*E.save(i)), ''));
end
ib = find(E.tot==E.best,1);
if E.maxAge(ib) > F.maxAge + cfg.extrapMargin
    fprintf('NOTE: best strategy runs tyres to age %d, beyond the %d laps seen in practice - verify with a long-run stint.\n', E.maxAge(ib), F.maxAge);
end
fprintf('\nBest viable option per number of stops (slower ones are rejected on pace)\n');
for m = 0:cfg.maxStops
    idx = find(E.m==m & E.feasible); if isempty(idx), continue; end
    [t,j] = min(E.tot(idx)); i = idx(j);
    fprintf('  %-34s %-11s +%.1f s\n', stopLabel(E.stops(i,:)), fmtTime(t), t-E.best);
end
fprintf('\nEvaluated and REJECTED on constraints (fastest of each stop count)\n');
any_ = false;
for m = 0:cfg.maxStops
    idx = find(E.m==m & ~E.feasible); if isempty(idx), continue; end
    [t,j] = min(E.tot(idx)); i = idx(j); any_ = true;
    fprintf('  %-34s %-11s %s\n', stopLabel(E.stops(i,:)), fmtTime(t), rejectReason(E,i,F,cfg));
end
if ~any_, fprintf('  (none - every enumerated strategy satisfied the constraints)\n'); end
fprintf('\nMonte Carlo (%d draws, same draws for every strategy; time for %d laps incl. safety-car scenarios)\n', cfg.nMC, E.N);
fprintf('  (regret and P(best) are measured against viable strategies; a negative regret on a [rejected] row = time it would gain if its constraint could be met)\n');
  fprintf('  %-34s %-9s %-9s %-9s %-8s %-8s %s\n','Strategy','Mean reg','P90 reg','P(best)','P(fuel)','Viable','Mean time');
[~, ord] = sort(MC.regMean + 1e6*~MC.viable);
for j = 1:numel(ord)
    s = ord(j); nm = MC.names{s}; if ~MC.viable(s), nm = [nm ' [rejected]']; end
    fprintf('  %-34s %-9.1f %-9.1f %-9.2f %-8.3f %-8d %s\n', nm, MC.regMean(s), MC.regP90(s), MC.win(s), MC.fail(s), MC.viable(s), fmtTime(MC.mean(s)));
end
a = MC.pair(1); b = MC.pair(2);
fprintf('  Gap between top two (by mean): %.2f s, standard error %.2f s -> %s\n', MC.mean(b)-MC.mean(a), MC.se, ...
    ternary(abs(MC.mean(b)-MC.mean(a)) < 2*MC.se, 'NOT distinguishable: choose on robustness', 'distinguishable'));
[~, k] = max(abs(MC.sens));
fprintf('  Most influential uncertain input on that gap: %s (rank corr %.2f)\n', MC.sensNames{k}, MC.sens(k));
end

function r = ternary(c, a, b)
if c, r = a; else, r = b; end
end
