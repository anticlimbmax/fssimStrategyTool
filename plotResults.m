function plotResults(L, F, E, MC, cfg)
% Figures: lap classification, tyre/fuel model fit, strategy landscape, Monte Carlo.
if nargin < 3, E = {}; MC = {}; end
cl = {[0.5 0.5 0.5],[0.85 0.2 0.1],[0.1 0.4 0.85],[0.9 0.6 0.1]};
figure('Name','Lap classification','Position',[50 50 900 420]); hold on; grid on;
lbl = {'excluded','push','race pace','managing'};
for c = 0:3
    m = L.class == c; if ~any(m), continue; end
    plot(find(m), L.lapTime(m), 'o', 'MarkerFaceColor', cl{c+1}, 'MarkerEdgeColor','k', 'DisplayName', lbl{c+1});
end
xlabel('Lap (in session order)'); ylabel('Lap time (s)'); title('Lap classification from telemetry'); legend('Location','best');
ylim([min(L.lapTime(L.class>0))-2, max(L.lapTime(L.class>0))+4]);

figure('Name','Tyre model','Position',[80 80 900 420]); hold on; grid on;
plot(F.age, F.tcorr, 'ko', 'MarkerFaceColor',[0.1 0.4 0.85], 'DisplayName', 'fuel-corrected race laps');
a = linspace(0, max(F.age)+3, 80);
lo = nan(size(a)); hi = lo; mid = F.p(1) + tyreEffect(F.p, a);
for i = 1:numel(a)
    g = F.Pboot(:,1) + F.Pboot(:,3)*a(i) + F.Pboot(:,4)*a(i)^2 + F.Pboot(:,5).*max(a(i)-F.Pboot(:,6),0);
    lo(i) = qtile(g, 0.05); hi(i) = qtile(g, 0.95);
end
fill([a fliplr(a)], [lo fliplr(hi)], [0.8 0.85 1], 'EdgeColor','none','FaceAlpha',0.5,'DisplayName','90% band');
plot(a, mid, 'r-', 'LineWidth', 2, 'DisplayName', ['fit: ' F.type]);
xlabel('Tyre age (laps on set)'); ylabel('Lap time at zero fuel (s)');
title(sprintf('Degradation (%s model), k = %.3f s/kg', F.type, F.p(2))); legend('Location','northwest');

for r = 1:numel(E)
    e = E{r}; mc = MC{r}; nm = sprintf('%d min', round(e.Tsec/60));
    figure('Name',['Strategy landscape ' nm],'Position',[100 100 1000 420]);
    subplot(1,2,1); hold on; grid on;
    i1 = find(e.m==1);
    if ~isempty(i1)
        [~,o] = sort(e.stops(i1,1)); plot(e.stops(i1(o),1), e.tot(i1(o))-e.best, 'b.-');
        xlabel('Stop at end of lap'); ylabel('Race time vs best (s)'); title(['1-stop: ' nm]);
    end
    subplot(1,2,2);
    i2 = find(e.m==2);
    if ~isempty(i2)
        M = nan(e.N-1, e.N-1);
        for q = 1:numel(i2), M(e.stops(i2(q),2), e.stops(i2(q),1)) = min(e.tot(i2(q))-e.best, 120); end
        imagesc(M, 'AlphaData', double(~isnan(M))); set(gca,'YDir','normal'); colorbar; xlabel('1st stop lap'); ylabel('2nd stop lap');
        title(['2-stop: time vs best (s, capped 120) ' nm]);
    else
        axis off; text(0.1,0.5,'no 2-stop strategies');
    end
    figure('Name',['Monte Carlo ' nm],'Position',[120 120 1100 700]);
    S = numel(mc.names); [~,ord] = sort(mc.regMean + 1e6*~mc.viable);
    subplot(2,2,1); barh(1:S, mc.regMean(ord)); set(gca,'YTick',1:S,'YTickLabel',mc.names(ord),'YDir','reverse');
    hold on; plot(mc.regP90(ord), 1:S, 'r*'); xlabel('Regret (s): bar = mean, * = P90'); title(['Regret ' nm]); grid on;
    subplot(2,2,2); bar(mc.win(ord)); set(gca,'XTick',1:S); xlabel('strategy (same order as left)'); ylabel('P(fastest)'); title('Win probability'); grid on;
    subplot(2,2,3); plot(mc.conv); grid on; xlabel('draws'); ylabel('mean gap, top two (s)'); title(sprintf('Convergence (se %.2f s)', mc.se));
    subplot(2,2,4); barh(mc.sens); set(gca,'YTick',1:numel(mc.sens),'YTickLabel',mc.sensNames); grid on;
    xlabel('Spearman corr with gap, top two'); title('Sensitivity');
end
end
