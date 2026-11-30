function diagnoseLaps(L)
% DIAGNOSELAPS  One line per lap: why it was kept or excluded. Read this first when laps vanish.
fprintf('\n lap  time    age set  wear    fuel0  bins pit cmpl inv out flag pen | class     reason\n');
for i = 1:numel(L.lapIndex)
    fprintf('%4d %7.2f %4d %3d %7.4f %6.1f %4d %3d %4d %3d %3d %4d %3d | %-9s %s\n', L.lapIndex(i), L.lapTime(i), L.age(i), ...
        L.tyreSet(i), L.wear(i), L.fuelStart(i), L.nBins(i), L.pit(i), L.complete(i), L.invalid(i), L.tyresOut(i), L.flag(i), ...
        L.penalty(i), L.className{L.class(i)+1}, L.reasonNames{L.reason(i)+1});
end
fprintf('\n');
end
