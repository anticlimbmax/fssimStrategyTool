function s = rejectReason(E, i, F, cfg)
% Why a strategy was rejected (empty if viable).
r = {};
if E.fTank(i),    r{end+1} = sprintf('needs %.1f L at normal fuel use > %.0f L tank, and even %.0f%% fuel saving is not enough', E.maxLoad(i), cfg.tankCapacity, cfg.maxFuelSavePct); end
if E.fExtrap(i),  r{end+1} = sprintf('tyre age %d laps > %d tested (+%d)', E.maxAge(i), F.maxAge, cfg.extrapMargin); end
if E.fMinStop(i), r{end+1} = sprintf('fewer than %d mandatory stops', cfg.minStops); end
if isempty(r), s = ''; else, s = strjoin(r, '; '); end
end
