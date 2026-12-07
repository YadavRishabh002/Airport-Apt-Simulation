%REPLOT_FIGURES  Regenerate Fig10 and Fig11 from saved .mat files.
%   Loads results/scaling.mat and results/robustness.mat.
%   Does NOT re-run any simulation.

if ~exist('results/scaling.mat','file') || ~exist('results/robustness.mat','file')
    error('Run run_scaling and run_robustness first to generate the .mat files.');
end

load('results/scaling.mat');
load('results/robustness.mat');

if ~exist('report_figures','dir'); mkdir('report_figures'); end

% =========================================================================
%% Fig 10
% =========================================================================
fig10 = figure('Visible','off','Position',[100 100 1000 420]);
tl10  = tiledlayout(fig10, 1, 2, 'Padding', 'compact');

% Tile 1: nodes vs hops (flat vs segmented)
nexttile(tl10);
plot(sc_nodes, sc_hopsFlat, 'b-o', 'LineWidth', 1.5, 'MarkerSize', 7, 'DisplayName', 'Flat (none)');
hold on;
plot(sc_nodes, sc_hopsSeg,  'r-s', 'LineWidth', 1.5, 'MarkerSize', 7, 'DisplayName', 'Segmented');
xlabel('Network nodes');
ylabel('Path hops STAFF1 \rightarrow IDSRV');
title('Nodes vs Hop Count');
ylim([0 6]);
yticks(0:1:6);
legend('Location', 'southeast');
grid on;

% Tile 2: nodes vs runtime
nexttile(tl10);
plot(sc_nodes, sc_runtime, 'k-^', 'LineWidth', 1.5, 'MarkerSize', 7);
xlabel('Network nodes');
ylabel('Wall-clock runtime (s)');
title('Nodes vs Runtime');
ylim([0, max(sc_runtime) * 1.3]);
grid on;

drawnow;
exportgraphics(fig10, 'report_figures/Fig10.png', 'Resolution', 300);
fprintf('Saved report_figures/Fig10.png\n');
close(fig10);

% =========================================================================
%% Fig 11
% =========================================================================
nParams = numel(paramLabels);

% Sort by range width (widest bar on top)
rangeW  = abs(seg_pct_hi - seg_pct_lo);
[~, sortIdx] = sort(rangeW, 'descend');

fig11 = figure('Visible','off','Position',[100 100 820 580]);
tl11  = tiledlayout(fig11, 1, 1, 'Padding', 'compact');
ax    = nexttile(tl11);
hold(ax, 'on');

barW = 0.5;
for i = 1:nParams
    pIdx = sortIdx(i);
    lo   = min(seg_pct_lo(pIdx), seg_pct_hi(pIdx));
    hi   = max(seg_pct_lo(pIdx), seg_pct_hi(pIdx));

    if rangeW(pIdx) < 0.01          % no-effect parameters
        % small diamond marker at baseline
        plot(ax, baselinePctRed, i, 'd', 'MarkerSize', 7, ...
             'MarkerFaceColor', [0.7 0.7 0.7], 'MarkerEdgeColor', [0.4 0.4 0.4]);
        text(ax, baselinePctRed - 0.1, i, ' no effect', ...
             'HorizontalAlignment', 'right', 'FontSize', 9, 'Color', [0.4 0.4 0.4]);
    else
        patch(ax, [lo hi hi lo], ...
              [i-barW/2, i-barW/2, i+barW/2, i+barW/2], ...
              [0.2 0.5 0.8], 'EdgeColor', 'none');
    end
end

% Baseline dashed line
xline(ax, baselinePctRed, 'k--', 'LineWidth', 1.5);
% Label to the RIGHT of the dashed line
text(ax, baselinePctRed + 0.1, 0.6, ...
     sprintf('Baseline %.1f%%', baselinePctRed), ...
     'HorizontalAlignment', 'left', 'FontSize', 8);

set(ax, 'YTick', 1:nParams, 'YTickLabel', paramLabels(sortIdx));
xlabel(ax, 'Segmentation % reduction in expected records (vs none)');
title(ax, 'Tornado: Sensitivity of Segmentation Effectiveness');
xlim(ax, [90, 100]);
ylim(ax, [0.3, nParams + 1.2]);
grid(ax, 'on');

drawnow;
exportgraphics(fig11, 'report_figures/Fig11.png', 'Resolution', 300);
fprintf('Saved report_figures/Fig11.png\n');
close(fig11);

fprintf('replot_figures complete.\n');
