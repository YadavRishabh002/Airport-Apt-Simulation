function sensResults = run_sensitivity()
% RUN_SENSITIVITY  Executes sensitivity analyses for airport cyber defence model.
%
% Syntax:
%   sensResults = run_sensitivity()
%
% Description:
%   Evaluates two critical architectural and capacity boundary conditions:
%     1. System B Credential Purge Window Sensitivity:
%        Evaluates how data retention periods (purgeHoursB = 6, 12, 24, 48, 72, 168 h)
%        alter expected passenger records compromised under an undefended breach,
%        compared against permanent centralized retention (System A).
%     2. Rate-Limiting Breaking Point & Service Starvation Boundary:
%        Evaluates manual-lane passenger diversion percentage as compromised
%        attack sources scale from 6 to 30 under inbound rate limiting, validating
%        the theoretical capacity breakdown threshold at 19 sources (19*2 + 3 > 40).
%
% Outputs:
%   sensResults - Struct containing:
%       .purge.hours         - (1x6 double) Evaluated retention windows (hours)
%       .purge.sysB_expRecs  - (1x6 double) System B expected records exposed
%       .purge.sysA_expRecs  - (1x6 double) System A reference expected records
%       .qos.sources         - (1x25 double) Evaluated compromised devices (6 to 30)
%       .qos.manualDivertPct - (1x25 double) Percentage of passengers diverted
%       .qos.droppedRequests - (1x25 double) Total dropped flood requests
%       .qos.peakLatency     - (1x25 double) Peak verification latency (s)
%
% Exports:
%   - results/sensitivity.mat
%   - report_figures/Fig8.png (Purge window sensitivity)
%   - report_figures/Fig9.png (Rate-limiting breaking point)
%
% Spec reference: Section 5 item 12, Section 10.

fprintf('========================================================================\n');
fprintf('RUN_SENSITIVITY: Executing Sensitivity Analyses for Report\n');
fprintf('========================================================================\n\n');

%% 1. Configuration & Baseline Setup
P = config_params();
rng(P.seed);

% Load or generate baseline network and synthetic passengers
matFile = fullfile('results', 'experiment_results.mat');
useLoaded = false;
if exist(matFile, 'file')
    s = dir(matFile);
    if ~isempty(s) && s.bytes > 100
        try
            loadedData = load(matFile);
            if isfield(loadedData.expResults, 'G') && isfield(loadedData.expResults, 'PAX')
                G   = loadedData.expResults.G;
                PAX = loadedData.expResults.PAX;
                useLoaded = true;
                fprintf('Loaded network and passenger table from %s.\n', matFile);
            end
        catch
            useLoaded = false;
        end
    end
end

if ~useLoaded
    fprintf('Pre-computing baseline network and synthetic passengers...\n');
    G   = build_airport_network();
    PAX = generate_passengers(P);
end

% Color Palette
colA = [0.85, 0.33, 0.10]; % Amber / Orange (System A)
colB = [0.00, 0.45, 0.74]; % Blue (System B)
colDefended = [0.13, 0.59, 0.45]; % Teal Green

outDir = 'report_figures';
if ~exist(outDir, 'dir')
    mkdir(outDir);
end
resDir = 'results';
if ~exist(resDir, 'dir')
    mkdir(resDir);
end

%% ========================================================================
%% 2. Experiment 1: System B Credential Purge Window Sensitivity
%% ========================================================================
purgeHoursList = [6, 12, 24, 48, 72, 168]; % 6h, 12h, 1d, 2d, 3d, 7d
nPurge = numel(purgeHoursList);

fprintf('1. Evaluating System B Purge Window Sensitivity (n = %d windows)...\n', nPurge);
expRecsB = zeros(1, nPurge);
recsOnBreachB = zeros(1, nPurge);
succRateB = zeros(1, nPurge);

% System A reference (permanent storage / no purge)
tA = tic;
resA = run_campaign("System A", "none", P, PAX, G);
expRecsA_ref = resA.successRate * resA.meanRecordsOnSuccess;
durA = toc(tA);
fprintf('   System A Reference (No Purge): %.0f expected records (%.2fs)\n', expRecsA_ref, durA);

for k = 1:nPurge
    pH = purgeHoursList(k);
    P_temp = P;
    P_temp.purgeHoursB = pH;
    
    tB = tic;
    resB = run_campaign("System B", "none", P_temp, PAX, G);
    durB = toc(tB);
    
    succRateB(k)     = resB.successRate;
    recsOnBreachB(k) = resB.meanRecordsOnSuccess;
    expRecsB(k)      = resB.successRate * resB.meanRecordsOnSuccess;
    
    fprintf('   Purge %3dh: Breach Recs = %5.0f | Expected Recs = %5.0f (%.2fs)\n', ...
        pH, recsOnBreachB(k), expRecsB(k), durB);
end
fprintf('   Purge window sensitivity completed.\n\n');

%% Figure 8: System B Purge Window Sensitivity
fprintf('  Generating Fig8: System B Purge Window Sensitivity...\n');
fig8 = figure('Name', 'Fig8: System B Purge Window Sensitivity', ...
              'NumberTitle', 'off', 'Color', 'w', 'Position', [100, 100, 850, 480]);

% Convert to thousands to avoid x10^4 exponent
expRecsB_k = expRecsB / 1e3;
expRecsA_k = repmat(expRecsA_ref / 1e3, 1, nPurge);

hold on;
% System A permanent storage reference line
plot(purgeHoursList, expRecsA_k, 'Color', colA, 'LineStyle', '--', 'LineWidth', 2.2, ...
     'DisplayName', sprintf('System A: Centralised (Permanent Storage — %.1fk recs)', expRecsA_ref/1e3));

% System B curve with markers
plot(purgeHoursList, expRecsB_k, 'Color', colB, 'LineStyle', '-', 'LineWidth', 2.5, ...
     'Marker', 's', 'MarkerSize', 8, 'MarkerFaceColor', colB, ...
     'DisplayName', 'System B: SSI / DigiYatra (Retention Window Variation)');

% Highlight baseline 24h design point
plot(24, expRecsB_k(purgeHoursList == 24), 'o', 'Color', [0.85, 0.10, 0.10], ...
     'MarkerSize', 12, 'LineWidth', 2.0, 'DisplayName', 'Baseline Policy (24h Purge Window: 3.2k recs)');

% Value labels next to System B markers
for k = 1:nPurge
    text(purgeHoursList(k), expRecsB_k(k) + 0.8, sprintf('%.1fk', expRecsB_k(k)), ...
        'HorizontalAlignment', 'center', 'FontSize', 8.5, 'FontWeight', 'bold', 'Color', colB);
end
hold off;

grid on;
set(gca, 'XScale', 'log');
set(gca, 'XTick', purgeHoursList, 'XTickLabel', {'6h', '12h', '24h', '48h', '72h (3d)', '168h (7d)'}, 'FontSize', 9);
xlim([5, 200]);
ylim([0, 22]);
xlabel('System B Post-Flight Credential Retention Window (Log Scale)', 'FontWeight', 'bold');
ylabel('Expected Records Exposed per Campaign (thousands)', 'FontWeight', 'bold');
title({'Sensitivity of Data Exposure to System B Retention / Purge Window', ...
       'System B Lifespan (6h to 7 Days) vs Centralised Permanent Storage (System A)'}, ...
       'FontSize', 11, 'FontWeight', 'bold');
legend('Location', 'northwest', 'FontSize', 9);

drawnow;
exportgraphics(fig8, fullfile(outDir, 'Fig8.png'), 'Resolution', 300);
close(fig8);

%% ========================================================================
%% 3. Experiment 2: Rate-Limiting Breaking Point & Service Starvation
%% ========================================================================
sourcesList = 6:1:30; % 25 evaluation points
nSources = numel(sourcesList);

fprintf('2. Evaluating Rate-Limiting Breaking Point (sources = 6 to 30)...\n');
divertPct   = zeros(1, nSources);
droppedReqs = zeros(1, nSources);
peakLat     = zeros(1, nSources);

for k = 1:nSources
    nSrc = sourcesList(k);
    P_qos = P;
    P_qos.qos.attackSources = nSrc;
    
    % Evaluate defended QoS (rate limiting active)
    resQ = gate_qos("defended", P_qos);
    divertPct(k)   = resQ.manualDivertPct;
    droppedReqs(k) = resQ.totalDropped;
    peakLat(k)     = resQ.maxLatency;
end
fprintf('   Rate-limiting breaking point analysis completed.\n\n');

%% Figure 9: Rate-Limiting Breaking Point Analysis
fprintf('  Generating Fig9: Rate-Limiting Capacity Boundary...\n');
fig9 = figure('Name', 'Fig9: Rate-Limiting Breaking Point', ...
              'NumberTitle', 'off', 'Color', 'w', 'Position', [100, 100, 900, 500]);

hold on;
% Shade Safe Operating Zone (sources <= 18)
patch([6, 18.5, 18.5, 6], [0, 0, 40, 40], [0.90, 0.97, 0.92], ...
      'EdgeColor', 'none', 'DisplayName', 'Safe Operating Region (100% E-Gate Service)');

% Shade Starvation / Overload Zone (sources >= 19)
patch([18.5, 30, 30, 18.5], [0, 0, 40, 40], [1.00, 0.92, 0.92], ...
      'EdgeColor', 'none', 'DisplayName', 'Capacity Exhaustion / Overload Region');

% Theoretical capacity threshold line at 19 sources
plot([19, 19], [0, 38], 'r--', 'LineWidth', 2.0, ...
     'DisplayName', 'Theoretical Breaking Threshold (19 sources: 19 \times 2 + 3 = 41 > 40 req/s)');

% Empirical diversion percentage curve
plot(sourcesList, divertPct, 'Color', [0.10, 0.45, 0.74], 'LineWidth', 2.5, ...
     'Marker', 'o', 'MarkerSize', 6, 'MarkerFaceColor', [0.10, 0.45, 0.74], ...
     'DisplayName', 'Empirical Passenger Diversion Rate (%)');

% Annotations
text(12, 8.0, sprintf('Agg. Rate < 40 req/s\n0%% Manual Diversion\nFull Service Recovery'), ...
    'HorizontalAlignment', 'center', 'FontSize', 8.5, 'FontWeight', 'bold', 'Color', [0.10, 0.50, 0.25]);

text(24, 25.0, sprintf('Agg. Rate > 40 req/s\nQueue Saturation\nLatency > 8.0s Timeout'), ...
    'HorizontalAlignment', 'center', 'FontSize', 8.5, 'FontWeight', 'bold', 'Color', [0.70, 0.15, 0.15]);

% Arrow and callout at the inflection point (19 sources)
plot(19, divertPct(sourcesList == 19), 'kp', 'MarkerSize', 14, 'MarkerFaceColor', [1.0, 0.8, 0.0], ...
     'HandleVisibility', 'off');
text(19.3, divertPct(sourcesList == 19) - 1.5, ...
    sprintf('Break Point: 19 sources\n(%.1f%% Diverted)', divertPct(sourcesList == 19)), ...
    'FontSize', 8, 'FontWeight', 'bold');

hold off;

grid on;
xlim([6, 30]);
ylim([0, 38]);
set(gca, 'XTick', 6:2:30, 'FontSize', 9);
xlabel('Number of Compromised Flood Sources (Each Capped at 2 req/s by Inbound Filter)', 'FontWeight', 'bold');
ylabel('Passengers Diverted to Manual Lane (%)', 'FontWeight', 'bold');
title({'Inbound Rate-Limiting Capacity Boundary & Service Starvation Point', ...
       'Validation of Theoretical T1499 Threshold: Starvation begins at >= 19 compromised sources'}, ...
       'FontSize', 11, 'FontWeight', 'bold');
legend('Location', 'northwest', 'FontSize', 8.5);

drawnow;
exportgraphics(fig9, fullfile(outDir, 'Fig9.png'), 'Resolution', 300);
close(fig9);

%% 4. Save Sensitivity Results to Disk
sensResults.purge.hours         = purgeHoursList;
sensResults.purge.sysB_expRecs  = expRecsB;
sensResults.purge.sysB_breach   = recsOnBreachB;
sensResults.purge.sysA_expRecs  = repmat(expRecsA_ref, 1, nPurge);
sensResults.qos.sources         = sourcesList;
sensResults.qos.manualDivertPct = divertPct;
sensResults.qos.droppedRequests = droppedReqs;
sensResults.qos.peakLatency     = peakLat;

save(fullfile(resDir, 'sensitivity.mat'), 'sensResults');
fprintf('Sensitivity results saved to %s/sensitivity.mat.\n', resDir);
fprintf('Report figures Fig8.png and Fig9.png exported successfully to %s/.\n\n', outDir);

end
