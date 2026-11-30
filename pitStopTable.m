function lines = pitStopTable(L)
% PITSTOPTABLE  Every pit visit found in the telemetry: time standing still, fuel added, tyres changed.
% Use it to check that the stops you logged are representative (extra pit-menu changes inflate the time).
lines = {};
for g = 1:max(L.pitGroup)
    rows = find(L.pitGroup == g);
    hold = sum(L.stopTime(rows)); fa = sum(L.fuelAdded(rows)); ty = any(L.wearReset(rows));
    tot  = sum(L.lapTime(rows));
    yn = 'no'; if ty, yn = 'yes'; end
    lines{end+1} = sprintf('Pit visit %d (lap index %s): stationary %.0f s | fuel added %.1f L | new tyres: %s | in/out lap time %.0f s', ...
        g, mat2str(L.lapIndex(rows)'), hold, fa, yn, tot); %#ok<AGROW>
end
if isempty(lines), lines = {'No pit visits found.'}; end
end
