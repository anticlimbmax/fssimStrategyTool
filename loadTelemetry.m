function D = loadTelemetry(file, wanted)
% LOADTELEMETRY  Read an Assetto Corsa telemetry export (tab separated, 1 row per
% distance bin). Only the channels in WANTED are loaded. Returns a struct of columns.
fid = fopen(file,'r');
if fid < 0, error('Cannot open %s', file); end
hdr = fgetl(fid); fclose(fid);
names = strsplit(strtrim(hdr), sprintf('\t'));
fmt = '';
for i = 1:numel(names)
    if any(strcmp(names{i}, {'carId','trackId'}))
        fmt = [fmt '%*s ']; %#ok<AGROW>
    elseif any(strcmp(names{i}, wanted))
        fmt = [fmt '%f ']; %#ok<AGROW>
    else
        fmt = [fmt '%*f ']; %#ok<AGROW>
    end
end
fid = fopen(file,'r');
C = textscan(fid, fmt, 'Delimiter','\t','HeaderLines',1);
fclose(fid);
keep = names(~strcmp(names,'carId') & ~strcmp(names,'trackId') & ismember(names, wanted));
D = struct();
for i = 1:numel(keep), D.(keep{i}) = C{i}; end
% optional channels default to zeros so the tool still runs without them
n = numel(D.lapIndex);
opt = {'lap_time_invalid','pit_status','pit_limiter','flags_status','penalties','tyres_out','brake','throttle'};
for i = 1:numel(opt)
    if ~isfield(D,opt{i}), D.(opt{i}) = zeros(n,1); end
end
D.trackLength = D.trackLength(1);
end
