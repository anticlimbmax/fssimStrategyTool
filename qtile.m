function q = qtile(x, p)
% Simple quantile with linear interpolation (no toolbox needed).
x = sort(x(~isnan(x(:))));
n = numel(x);
if n == 0, q = NaN; return; end
pos = 1 + (n-1)*p; lo = floor(pos); hi = ceil(pos);
q = x(lo) + (pos-lo)*(x(hi)-x(lo));
end
