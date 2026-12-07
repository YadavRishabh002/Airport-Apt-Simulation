function make_plots()
% MAKE_PLOTS  Generates publication-quality figures (Fig1 to Fig7) for final report.
%
% Syntax:
%   make_plots()
%
% Description:
%   Loads simulation outcomes from results/experiment_results.mat (does NOT
%   re-run the campaign) and exports high-resolution 300 DPI figures to
%   the report_figures/ directory:
%     Fig1 - Attack success rate by preset (A vs B) with 95% CI error bars
%     Fig2 - Key Figure: Expected records exposed per campaign (log-scale y-axis)
%     Fig3 - Fake boarding passes accepted at e-gates (T1565.002)
%     Fig4 - Single-defence ranking sorted by % reduction in expected records
%     Fig5 - Active records held in IDSRV over 21 days (accumulation vs purge)
%     Fig6 - Gate QoS throughput and verification latency under T1499 DoS flood
%     Fig7 - Defence-in-depth summary: None vs Segmentation vs All controls
%
% Design Guidelines:
%   - System A (Centralised): Amber / Orange [0.85, 0.33, 0.10]
%   - System B (SSI / DigiYatra): Blue [0.00, 0.45, 0.74]
%   - No hidden x10^n exponents (scaled in thousands or log scale)
%   - drawnow before every exportgraphics for WebGL sync
%
% Spec reference: Section 5 item 12.

%% 1. Load Pre-Computed Experiment Results
matFile = fullfile('results', 'experiment_results.mat');

fprintf('========================================================================\n');
fprintf('MAKE_PLOTS: Generating Report Figures (Fig1 to Fig7)\n');
fprintf('========================================================================\n');

needsRun = false;
if ~exist(matFile, 'file')
    needsRun = true;
else
    s = dir(matFile);
    if isempty(s) || s.bytes < 100
        needsRun = true;
    end
end

if needsRun
    fprintf('results/experiment_results.mat is missing or empty (cloud sync placeholder).\n');
    fprintf('Executing run_experiment() once to generate and save results...\n\n');
    expResults = run_experiment();
else
    try
        fprintf('Loading: %s...\n', matFile);
        loadedData = load(matFile);
        expResults = loadedData.expResults;
    catch
        fprintf('Could not read %s. Re-generating results with run_experiment()...\n\n', matFile);
        expResults = run_experiment();
    end
end

P       = expResults.P;
if isfield(expResults, 'PAX') && ~isempty(expResults.PAX)
    PAX = expResults.PAX;
else
    PAX = generate_passengers(P);
end
mTable  = expResults.tables.master;
rTable  = expResults.tables.ranking;
qosNorm = expResults.qos.normal;
qosAtt  = expResults.qos.attack;
qosDef  = expResults.qos.defended;

% Color Palette
colA = [0.85, 0.33, 0.10]; % Amber / Orange: System A (Centralised)
colB = [0.00, 0.45, 0.74]; % Blue:           System B (SSI / DigiYatra)
colDefended = [0.13, 0.59, 0.45]; % Teal Green

% Create output directory
outDir = 'report_figures';
if ~exist(outDir, 'dir')
    mkdir(outDir);
end

shortLabels = [ ...
    "none", "training", "mfa", "segment", "honey", "egress", "msgauth", "ratelimit", "all" ...
];
nPres = height(mTable);
xPresets = 1:nPres;

fprintf('Exporting figures to %s/ at 300 DPI...\n\n', outDir);

%% ========================================================================
%% FIGURE 1: Attack Success Rate by Preset with 95% CI Error Bars
%% ========================================================================
fprintf('  Generating Fig1: Attack Success Rate with 95%% CI...\n');
fig1 = figure('Name', 'Fig1: Attack Success Rate across Presets', ...
              'NumberTitle', 'off', 'Color', 'w', 'Position', [100, 100, 850, 480]);

yA = mTable.SysA_Success_Pct;
yB = mTable.SysB_Success_Pct;
ciA = mTable.SysA_Success_CI95;
ciB = mTable.SysB_Success_CI95;

b1 = bar(xPresets, [yA, yB], 'grouped');
b1(1).FaceColor = colA;
b1(2).FaceColor = colB;
hold on;

xEP1 = b1(1).XEndPoints;
xEP2 = b1(2).XEndPoints;
errorbar(xEP1, yA, ciA, 'k.', 'LineWidth', 1.2, 'CapSize', 6);
errorbar(xEP2, yB, ciB, 'k.', 'LineWidth', 1.2, 'CapSize', 6);

% Value labels on top of bars
for i = 1:nPres
    if yA(i) > 0
        text(xEP1(i), yA(i) + ciA(i) + 2.0, sprintf('%.1f%%', yA(i)), ...
            'HorizontalAlignment', 'center', 'FontSize', 8, 'FontWeight', 'bold');
    else
        text(xEP1(i), 2.5, '0.0%', 'HorizontalAlignment', 'center', ...
            'FontSize', 8, 'FontWeight', 'bold');
    end
end
hold off;

grid on;
set(gca, 'XTick', xPresets, 'XTickLabel', shortLabels, 'FontSize', 9);
xlabel('D3FEND Defence Preset', 'FontWeight', 'bold');
ylabel('Attack Success Rate (%)', 'FontWeight', 'bold');
title({'APT Campaign Attack Success Rate across D3FEND Presets', ...
       'System A (Centralised) vs System B (SSI / DigiYatra) with 95% Confidence Intervals'}, ...
       'FontSize', 11, 'FontWeight', 'bold');
legend({'System A (Centralised)', 'System B (SSI / DigiYatra)'}, ...
       'Location', 'northeast', 'FontSize', 9);
ylim([0, 75]);

drawnow;
exportgraphics(fig1, fullfile(outDir, 'Fig1.png'), 'Resolution', 300);
close(fig1);

%% ========================================================================
%% FIGURE 2: KEY FIGURE — Expected Records Exposed per Campaign (Log Scale)
%% ========================================================================
fprintf('  Generating Fig2: KEY FIGURE — Expected Records Exposed (Log Scale)...\n');
fig2 = figure('Name', 'Fig2: Expected Records Exposed per Campaign', ...
              'NumberTitle', 'off', 'Color', 'w', 'Position', [100, 100, 900, 520]);

expA = mTable.SysA_ExpectedRecs;
expB = mTable.SysB_ExpectedRecs;

% For log-scale rendering, set floor at 0.2 for zero values
logFloor = 0.2;
plotExpA = max(expA, logFloor);
plotExpB = max(expB, logFloor);

b2 = bar(xPresets, [plotExpA, plotExpB], 'grouped');
b2(1).FaceColor = colA;
b2(2).FaceColor = colB;
set(gca, 'YScale', 'log');
grid on;

% Add precise numeric value labels above each bar
xEP1 = b2(1).XEndPoints;
xEP2 = b2(2).XEndPoints;

for i = 1:nPres
    % System A label
    if expA(i) > 0
        lblA = sprintf('%s', num2str(expA(i)));
    else
        lblA = '0';
    end
    text(xEP1(i), plotExpA(i) * 1.45, lblA, 'HorizontalAlignment', 'center', ...
        'FontSize', 7.5, 'FontWeight', 'bold', 'Color', colA * 0.7);

    % System B label
    if expB(i) > 0
        lblB = sprintf('%s', num2str(expB(i)));
    else
        lblB = '0';
    end
    text(xEP2(i), plotExpB(i) * 1.45, lblB, 'HorizontalAlignment', 'center', ...
        'FontSize', 7.5, 'FontWeight', 'bold', 'Color', colB * 0.7);
end

set(gca, 'XTick', xPresets, 'XTickLabel', shortLabels, 'FontSize', 9);
set(gca, 'YTick', [1, 10, 100, 1000, 10000, 50000], ...
         'YTickLabel', {'1', '10', '100', '1k', '10k', '50k'});
ylim([0.15, 80000]);
xlabel('D3FEND Defence Preset', 'FontWeight', 'bold');
ylabel('Expected Records Exposed per Campaign (Log Scale)', 'FontWeight', 'bold');
title({'Expected Passenger Records Exposed per APT Campaign (Log Scale)', ...
       'Key Principle: Defences reduce breach probability; SSI reduces per-breach data loss'}, ...
       'FontSize', 11, 'FontWeight', 'bold');
legend({'System A (Centralised)', 'System B (SSI / DigiYatra)'}, ...
       'Location', 'northoutside', 'Orientation', 'horizontal', 'FontSize', 9);

drawnow;
exportgraphics(fig2, fullfile(outDir, 'Fig2.png'), 'Resolution', 300);
close(fig2);

%% ========================================================================
%% FIGURE 3: Fake Gate Passes Accepted by Preset (T1565.002)
%% ========================================================================
fprintf('  Generating Fig3: Fake Gate Passes Accepted (T1565.002)...\n');
fig3 = figure('Name', 'Fig3: Gate Spoofing Passes', ...
              'NumberTitle', 'off', 'Color', 'w', 'Position', [100, 100, 850, 480]);

fakeA = mTable.SysA_FakePasses;
fakeB = mTable.SysB_FakePasses;

b3 = bar(xPresets, [fakeA, fakeB], 'grouped');
b3(1).FaceColor = colA;
b3(2).FaceColor = colB;
grid on;

xEP1 = b3(1).XEndPoints;
xEP2 = b3(2).XEndPoints;

for i = 1:nPres
    if fakeA(i) >= 1.0
        text(xEP1(i), fakeA(i) + 0.5, sprintf('%.1f', fakeA(i)), ...
            'HorizontalAlignment', 'center', 'FontSize', 8, 'FontWeight', 'bold');
    else
        text(xEP1(i), fakeA(i) + 0.4, sprintf('%.2f', fakeA(i)), ...
            'HorizontalAlignment', 'center', 'FontSize', 7.5, 'FontWeight', 'bold');
    end
    text(xEP2(i), fakeB(i) + 0.4, sprintf('%.2f', fakeB(i)), ...
        'HorizontalAlignment', 'center', 'FontSize', 7.5, 'FontWeight', 'bold');
end

set(gca, 'XTick', xPresets, 'XTickLabel', shortLabels, 'FontSize', 9);
xlabel('D3FEND Defence Preset', 'FontWeight', 'bold');
ylabel('Mean Accepted Fake Passes (out of 20)', 'FontWeight', 'bold');
title({'E-Gate Manipulation Resistance (T1565.002)', ...
       'Fake Boarding Passes Accepted: Signed Credentials (msgAuth) & SSI Signature Contrast'}, ...
       'FontSize', 11, 'FontWeight', 'bold');
legend({'System A (Centralised)', 'System B (SSI / DigiYatra)'}, ...
       'Location', 'northeast', 'FontSize', 9);
ylim([0, 16]);

drawnow;
exportgraphics(fig3, fullfile(outDir, 'Fig3.png'), 'Resolution', 300);
close(fig3);

%% ========================================================================
%% FIGURE 4: Single-Defence Ranking Sorted Descending by Marginal Value
%% ========================================================================
fprintf('  Generating Fig4: Single-Defence Ranking (Marginal Value Sorted)...\n');
fig4 = figure('Name', 'Fig4: Single-Defence Ranking', ...
              'NumberTitle', 'off', 'Color', 'w', 'Position', [100, 100, 950, 520]);

defNames   = rTable.D3FEND_Defence;
margRedA   = rTable.SysA_MarginalReducPct;
margRedB   = rTable.SysB_MarginalReducPct;

% Sort descending by System A marginal expected records reduction
[sortedRedA, sortIdx] = sort(margRedA, 'descend');
sortedRedB = margRedB(sortIdx);
sortedNames = defNames(sortIdx);

% In barh, bottom-to-top order is y = 1:N, so invert for top-to-bottom
nControls = numel(sortedRedA);
yOrder = nControls:-1:1;
sortedRedA_rev = sortedRedA(yOrder);
sortedRedB_rev = sortedRedB(yOrder);
sortedNames_rev = sortedNames(yOrder);

b4 = barh(1:nControls, [sortedRedA_rev, sortedRedB_rev], 'grouped');
b4(1).FaceColor = colA;
b4(2).FaceColor = colB;
grid on;

yEP1 = b4(1).XEndPoints;
yEP2 = b4(2).XEndPoints;

% Add percentage text labels
for i = 1:nControls
    valA = sortedRedA_rev(i);
    valB = sortedRedB_rev(i);
    origIdx = nControls - i + 1;
    nameStr = sortedNames(origIdx);
    
    if valA > 0
        text(valA + 1.5, yEP1(i), sprintf('%.1f%%', valA), ...
            'VerticalAlignment', 'middle', 'FontSize', 8, 'FontWeight', 'bold', 'Color', colA);
        text(valB + 1.5, yEP2(i), sprintf('%.1f%%', valB), ...
            'VerticalAlignment', 'middle', 'FontSize', 8, 'FontWeight', 'bold', 'Color', colB);
    else
        % Annotate msgAuth and rateLimit explicitly
        text(1.5, mean([yEP1(i), yEP2(i)]), ...
            '0.0% — acts on gates / availability, not on the break-in', ...
            'VerticalAlignment', 'middle', 'FontSize', 8.5, 'FontAngle', 'italic', ...
            'Color', [0.35, 0.35, 0.35], 'FontWeight', 'bold');
    end
end

set(gca, 'YTick', 1:nControls, 'YTickLabel', sortedNames_rev, 'FontSize', 9);
xlabel('Reduction in Expected Records Compromised vs Baseline (%)', 'FontWeight', 'bold');
title({'D3FEND Single-Control Effectiveness Ranking', ...
       'Sorted Descending by Percentage Reduction in Expected Records Lost per Campaign'}, ...
       'FontSize', 11, 'FontWeight', 'bold');
legend({'System A (Centralised)', 'System B (SSI / DigiYatra)'}, ...
       'Location', 'southeast', 'FontSize', 9);
xlim([0, 118]);

drawnow;
exportgraphics(fig4, fullfile(outDir, 'Fig4.png'), 'Resolution', 300);
close(fig4);

%% ========================================================================
%% FIGURE 5: Active Records in IDSRV over 21 Days (A Accumulates, B Purges)
%% ========================================================================
fprintf('  Generating Fig5: Identity Store Exposure Dynamics (21 Days)...\n');
fig5 = figure('Name', 'Fig5: Records in Identity Store over 21 Days', ...
              'NumberTitle', 'off', 'Color', 'w', 'Position', [100, 100, 850, 480]);

tHours = 0:1:(P.nDays * 24); % 0 to 504 hours
tDays  = tHours / 24;

recsA = records_in_store(PAX, P, 'System A', tHours);
recsB = records_in_store(PAX, P, 'System B', tHours);

% Scaled in thousands to eliminate x10^4 exponent
recsA_k = recsA / 1e3;
recsB_k = recsB / 1e3;

% Mean campaign start window: [120, 144] -> mean = 132 h (Day 5.5)
% Mean time to breach = mean duration of the SUCCESSFUL undefended trials only (58.1 h).
% (Fixed 27 Nov 2026: earlier versions used SysA_Dwell_h = 49.7 h, which is the mean
%  duration of all 1,000 trials including those detected early.)
meanStartHour  = mean(P.campaignStartWindow);   % 132 h
rNone          = expResults.campaign.sysA{1};
meanDwellHour  = mean(rNone.totalHours(rNone.success)); % 58.1 h
meanBreachHour = meanStartHour + meanDwellHour; % ~190.1 h
meanBreachDay  = meanBreachHour / 24;           % ~7.9

% Records at mean breach time
recsA_breach = records_in_store(PAX, P, 'System A', meanBreachHour) / 1e3; % ~29.1k
recsB_breach = records_in_store(PAX, P, 'System B', meanBreachHour) / 1e3; % ~5.3k
reductionPct = (1 - recsB_breach / recsA_breach) * 100;

hold on;
% Shade Campaign start window (day 5-6)
patch([120/24, 144/24, 144/24, 120/24], [0, 0, 85, 85], ...
      [1.0, 0.90, 0.90], 'EdgeColor', 'none', 'DisplayName', 'Campaign start window (day 5-6)');

plot(tDays, recsA_k, 'Color', colA, 'LineWidth', 2.5, ...
     'DisplayName', 'System A: Centralised (No Purge — Permanent Accumulation)');
plot(tDays, recsB_k, 'Color', colB, 'LineWidth', 2.5, ...
     'DisplayName', 'System B: SSI / DigiYatra (24h Post-Flight Purge Window)');

% Highlight mean breach time contrast at Day 7.6 (~181.7 h)
plot([meanBreachDay, meanBreachDay], [recsB_breach, recsA_breach], 'k:', 'LineWidth', 1.5, 'HandleVisibility', 'off');
plot(meanBreachDay, recsA_breach, 'o', 'Color', colA, 'MarkerFaceColor', colA, 'MarkerSize', 6, 'HandleVisibility', 'off');
plot(meanBreachDay, recsB_breach, 's', 'Color', colB, 'MarkerFaceColor', colB, 'MarkerSize', 6, 'HandleVisibility', 'off');

text(meanBreachDay + 0.3, 30.0, sprintf('Mean breach time, successful attacks (Day %.1f):\n  System A: ~%.1fk records\n  System B: ~%.1fk records\n  -> %.1f%% Reduction', ...
    meanBreachDay, recsA_breach, recsB_breach, reductionPct), ...
    'FontSize', 8.5, 'FontWeight', 'bold', 'BackgroundColor', [1, 1, 1, 0.85], ...
    'EdgeColor', [0.75, 0.75, 0.75]);
hold off;

grid on;
xlabel('Simulation Time (Days)', 'FontWeight', 'bold');
ylabel('Active Records in IDSRV (thousands)', 'FontWeight', 'bold');
title({'Active Passenger Records in Identity Store over 21-Day Period', ...
       'Centralised Accumulation (System A) vs DigiYatra 24h Ephemeral Purge (System B)'}, ...
       'FontSize', 11, 'FontWeight', 'bold');
legend('Location', 'northwest', 'FontSize', 9);
ylim([0, 85]);
xlim([0, 21]);

drawnow;
exportgraphics(fig5, fullfile(outDir, 'Fig5.png'), 'Resolution', 300);
close(fig5);

%% ========================================================================
%% FIGURE 6: Gate QoS Throughput & Verification Latency under T1499 Flood
%% ========================================================================
fprintf('  Generating Fig6: Gate QoS Throughput & Latency (T1499 Flood)...\n');
fig6 = figure('Name', 'Fig6: Gate QoS under T1499 Flood', ...
              'NumberTitle', 'off', 'Color', 'w', 'Position', [100, 100, 950, 480]);

tl6 = tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl6, {'E-Gate Quality of Service (QoS) Dynamics under T1499 Flood Attack', ...
            'Normal Baseline vs Unmitigated DoS Flood vs Inbound Rate-Limiting Countermeasure'}, ...
            'FontSize', 11, 'FontWeight', 'bold');

timeMin = qosNorm.time / 60; % 0 to 30 minutes
T = P.qos.duration;

% --- Tile 1: E-Gate Passenger Throughput (Pax / Min) ---
nexttile(1);
hold on;
patch([P.qos.attackStart/60, P.qos.attackEnd/60, P.qos.attackEnd/60, P.qos.attackStart/60], ...
      [0, 0, 90, 90], [1.0, 0.90, 0.90], 'EdgeColor', 'none', 'DisplayName', 'T1499 Flood Attack Window');

plot(timeMin, qosNorm.egatePaxRate, 'Color', colDefended, 'LineWidth', 2.8, ...
     'DisplayName', 'Normal Baseline');
plot(timeMin, qosAtt.egatePaxRate, 'Color', colA, 'LineWidth', 2.0, ...
     'LineStyle', '--', 'DisplayName', 'Attack (Unmitigated Flood)');
plot(timeMin, qosDef.egatePaxRate, 'Color', colB, 'LineWidth', 1.8, ...
     'LineStyle', ':', 'DisplayName', 'Defended (Rate-Limited) — Identical to Normal');
hold off;
grid on;
xlim([1, T/60]); % Omit minute 0-1 warm-up
ylim([0, 90]);
xlabel('Simulation Time (Minutes)', 'FontWeight', 'bold');
ylabel('E-Gate Throughput (Passengers / Min)', 'FontWeight', 'bold');
title('E-Gate Passenger Throughput', 'FontSize', 10, 'FontWeight', 'bold');

% --- Tile 2: IDSRV Verification Latency vs Timeout ---
nexttile(2);
hold on;
patch([P.qos.attackStart/60, P.qos.attackEnd/60, P.qos.attackEnd/60, P.qos.attackStart/60], ...
      [0, 0, 12, 12], [1.0, 0.90, 0.90], 'EdgeColor', 'none', 'DisplayName', 'T1499 Flood Attack Window');

plot([0, T/60], [P.qos.timeout, P.qos.timeout], 'Color', [0.2, 0.2, 0.2], ...
     'LineStyle', '-.', 'LineWidth', 1.8, ...
     'DisplayName', sprintf('Timeout Threshold (%.1f s)', P.qos.timeout));

plot(timeMin, qosNorm.latency, 'Color', colDefended, 'LineWidth', 2.8, ...
     'DisplayName', 'Normal Baseline');
plot(timeMin, qosAtt.latency, 'Color', colA, 'LineWidth', 2.0, ...
     'LineStyle', '--', 'DisplayName', 'Attack (Unmitigated Flood)');
plot(timeMin, qosDef.latency, 'Color', colB, 'LineWidth', 1.8, ...
     'LineStyle', ':', 'DisplayName', 'Defended (Rate-Limited) — Identical to Normal');
hold off;
grid on;
xlim([0, T/60]);
ylim([0, 12]);
xlabel('Simulation Time (Minutes)', 'FontWeight', 'bold');
ylabel('Queue Delay / Latency (Seconds)', 'FontWeight', 'bold');
title('Verification Latency vs Timeout', 'FontSize', 10, 'FontWeight', 'bold');

% Shared South Legend wrapping into 2 rows (NumColumns = 3)
lg6 = legend({'T1499 Flood Attack Window', ...
              sprintf('Timeout Threshold (%.1f s)', P.qos.timeout), ...
              'Normal Baseline', ...
              'Attack (Unmitigated Flood)', ...
              'Defended (Rate-Limited) — Identical to Normal'}, ...
              'FontSize', 8);
lg6.NumColumns = 3;
lg6.Layout.Tile = 'south';

drawnow;
exportgraphics(fig6, fullfile(outDir, 'Fig6.png'), 'Resolution', 300);
close(fig6);

%% ========================================================================
%% FIGURE 7: Defence-in-Depth Summary (None vs Best Single vs All)
%% ========================================================================
fprintf('  Generating Fig7: Defence-in-Depth Progression Summary...\n');
fig7 = figure('Name', 'Fig7: Defence-in-Depth Summary', ...
              'NumberTitle', 'off', 'Color', 'w', 'Position', [100, 100, 1000, 450]);

tl7 = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl7, {'Defence-in-Depth Progression — Undefended vs Segmentation vs Full Defence', ...
            'Key Metrics across System A (Centralised) and System B (SSI / DigiYatra)'}, ...
            'FontSize', 11, 'FontWeight', 'bold');

compIdx = [1, 4, 9]; % "none", "segmentation_only", "all"
compLabels = ["Undefended", "Segmentation", "Full Defence"];
xComp = 1:3;

% --- Tile 1: Campaign Success Rate (%) ---
nexttile(1);
sA = mTable.SysA_Success_Pct(compIdx);
sB = mTable.SysB_Success_Pct(compIdx);
b7_1 = bar(xComp, [sA, sB], 'grouped');
b7_1(1).FaceColor = colA;
b7_1(2).FaceColor = colB;
grid on;
set(gca, 'XTick', xComp, 'XTickLabel', compLabels, 'FontSize', 9);
ylabel('Attack Success Rate (%)', 'FontWeight', 'bold');
title('Campaign Attack Success', 'FontSize', 10, 'FontWeight', 'bold');
ylim([0, 75]);

x1 = b7_1(1).XEndPoints;
for k = 1:3
    text(x1(k), sA(k) + 2.5, sprintf('%.1f%%', sA(k)), ...
        'HorizontalAlignment', 'center', 'FontSize', 8, 'FontWeight', 'bold');
end

% --- Tile 2: Expected Records Exposed (thousands) ---
nexttile(2);
eA = mTable.SysA_ExpectedRecs(compIdx) / 1e3;
eB = mTable.SysB_ExpectedRecs(compIdx) / 1e3;
b7_2 = bar(xComp, [eA, eB], 'grouped');
b7_2(1).FaceColor = colA;
b7_2(2).FaceColor = colB;
grid on;
set(gca, 'XTick', xComp, 'XTickLabel', compLabels, 'FontSize', 9);
ylabel('Expected Records Exposed (thousands)', 'FontWeight', 'bold');
title('Expected Records Lost', 'FontSize', 10, 'FontWeight', 'bold');
ylim([0, 22]);

x1 = b7_2(1).XEndPoints;
x2 = b7_2(2).XEndPoints;
for k = 1:3
    if eA(k) >= 1.0
        text(x1(k), eA(k) + 0.8, sprintf('%.1fk', eA(k)), ...
            'HorizontalAlignment', 'center', 'FontSize', 8, 'FontWeight', 'bold');
    else
        text(x1(k), eA(k) + 0.8, sprintf('%.0f', eA(k) * 1e3), ...
            'HorizontalAlignment', 'center', 'FontSize', 8, 'FontWeight', 'bold');
    end
    
    if eB(k) >= 1.0
        text(x2(k), eB(k) + 0.8, sprintf('%.1fk', eB(k)), ...
            'HorizontalAlignment', 'center', 'FontSize', 8, 'FontWeight', 'bold');
    else
        text(x2(k), eB(k) + 0.8, sprintf('%.0f', eB(k) * 1e3), ...
            'HorizontalAlignment', 'center', 'FontSize', 8, 'FontWeight', 'bold');
    end
end

% --- Tile 3: Accepted Fake Passes ---
nexttile(3);
fA = mTable.SysA_FakePasses(compIdx);
fB = mTable.SysB_FakePasses(compIdx);
b7_3 = bar(xComp, [fA, fB], 'grouped');
b7_3(1).FaceColor = colA;
b7_3(2).FaceColor = colB;
grid on;
set(gca, 'XTick', xComp, 'XTickLabel', compLabels, 'FontSize', 9);
ylabel('Accepted Fake Gate Passes', 'FontWeight', 'bold');
title('Gate Spoofing Passes', 'FontSize', 10, 'FontWeight', 'bold');
ylim([0, 16]);

x1 = b7_3(1).XEndPoints;
x2 = b7_3(2).XEndPoints;
for k = 1:3
    text(x1(k), fA(k) + 0.6, sprintf('%.2f', fA(k)), ...
        'HorizontalAlignment', 'center', 'FontSize', 8, 'FontWeight', 'bold');
    text(x2(k), fB(k) + 0.6, sprintf('%.2f', fB(k)), ...
        'HorizontalAlignment', 'center', 'FontSize', 8, 'FontWeight', 'bold');
end

% Shared South Legend
lg7 = legend({'System A (Centralised)', 'System B (SSI / DigiYatra)'}, 'FontSize', 9);
lg7.Layout.Tile = 'south';

drawnow;
exportgraphics(fig7, fullfile(outDir, 'Fig7.png'), 'Resolution', 300);
close(fig7);

fprintf('\nAll 7 report figures exported successfully to %s/ (Fig1.png - Fig7.png).\n', outDir);

end
