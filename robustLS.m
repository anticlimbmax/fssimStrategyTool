function [b, w] = robustLS(X, y, prior)
% Robust least squares (Tukey bisquare IRLS) with an optional Gaussian prior on ONE coefficient.
%   prior.col : column of X that carries the prior (e.g. the fuel-mass coefficient k)
%   prior.mu  : prior mean       prior.w : weight = sigmaLap / priorSD
% The prior is added as a pseudo-observation, so X'X can never be rank deficient in that
% column (this is what removes the "Rank deficient, rank = 2" warnings: inside one stint
% fuel mass and tyre age are perfectly collinear). pinv is used, so no warnings are thrown.
n = size(X,1); p = size(X,2);
hasPrior = nargin > 2 && ~isempty(prior);
if hasPrior
    Xp = zeros(1,p); Xp(prior.col) = prior.w; yp = prior.w*prior.mu;
else
    Xp = zeros(0,p); yp = zeros(0,1);
end
w = ones(n,1);
b = pinv([X; Xp])*[y; yp];
if n <= p, return; end
for it = 1:30
    r = y - X*b;
    s = 1.4826*median(abs(r - median(r)));
    if s < 1e-9, break; end
    u = r/(4.685*s);
    w = (abs(u) < 1).*(1 - u.^2).^2;
    if sum(w > 0) <= p, w = ones(n,1); break; end
    sw = sqrt(w);
    bn = pinv([X.*sw; Xp])*[y.*sw; yp];
    done = norm(bn-b) < 1e-8*(1+norm(b));
    b = bn;
    if done, break; end
end
end
