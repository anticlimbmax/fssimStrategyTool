function s = stopLabel(stops)
% Human-readable label for a row of stop laps (NaN padded).
v = stops(~isnan(stops));
if isempty(v)
    s = 'No stop';
else
    s = sprintf('%d-stop (end of lap %s)', numel(v), strjoin(arrayfun(@num2str, v, 'UniformOutput', false), ', '));
end
end
