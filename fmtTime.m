function s = fmtTime(sec)
% seconds -> m:ss.s or h:mm:ss.s
h = floor(sec/3600); m = floor((sec - 3600*h)/60); r = sec - 3600*h - 60*m;
if h > 0, s = sprintf('%d:%02d:%04.1f', h, m, r); else, s = sprintf('%d:%04.1f', m, r); end
end
