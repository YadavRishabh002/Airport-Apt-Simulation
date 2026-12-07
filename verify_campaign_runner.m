%% VERIFY_CAMPAIGN_RUNNER: Test Runner and Validator for Module 8
% MITRE ATT&CK - D3FEND Cyber Defence Simulation Framework
% Verifies Monte Carlo campaign runner, System A vs System B contrast,
% and analytical validation against closed-form multi-step formula.

clear; clc; close all;

fprintf('========================================================================\n');
fprintf('VERIFY_CAMPAIGN_RUNNER: Module 8 Test Runner\n');
fprintf('========================================================================\n\n');

%% 1. Load Parameters and Pre-Build Network & Passengers
fprintf('Loading configuration and generating synthetic baseline...\n');
P = config_params();
G = build_airport_network();
PAX = generate_passengers(P);

nTrials = P.nTrials;
fprintf('Ready. Simulating %d Monte Carlo trials per scenario.\n\n', nTrials);

%% 2. Exact Theoretical Closed-Form Campaign Success Formula
% Uses the verified Module 7 formula for each independent step and hop:
% q = (1 - pd) * (1 - ps);  S = (1 - q^M)/(1 - q);  pSucc = (1 - pd) * ps * S
M = 1 + P.maxRetries; % M = 4 attempts max

stepSuccProb = @(ps, pd) (1 - pd) * ps * (1 - ((1 - pd)*(1 - ps))^M) / (1 - (1 - pd)*(1 - ps));

p1 = stepSuccProb(P.step1.p, P.step1.detect); % Step 1: Initial Access (0.60, 0.05)
p2 = stepSuccProb(P.step2.p, P.step2.detect); % Step 2: Persistence (0.80, 0.05)
p3 = stepSuccProb(P.step3.p, P.step3.detect); % Step 3: Discovery (0.90, 0.05)
pHop = stepSuccProb(P.hop.p, P.hop.detect);   % Per-hop lateral movement (0.85, 0.03)
p4 = pHop ^ 4;                               % Step 4: 4 hops on undefended path
p5 = stepSuccProb(P.step5.p, P.step5.detect); % Step 5: Collection (0.90, 0.05)
p6 = stepSuccProb(P.step6.p, P.step6.detect); % Step 6: Exfiltration (0.85, 0.05)

pTheorySuccess = p1 * p2 * p3 * p4 * p5 * p6;

fprintf('--- Analytical Expected Probabilities (Undefended) ---\n');
fprintf('  Step 1 (T1566.001 - Initial Access) : P = %.4f (%.2f%%)\n', p1, p1*100);
fprintf('  Step 2 (T1078     - Persistence)    : P = %.4f (%.2f%%)\n', p2, p2*100);
fprintf('  Step 3 (T1046     - Discovery)      : P = %.4f (%.2f%%)\n', p3, p3*100);
fprintf('  Step 4 (T1021     - 4 Graph Hops)   : P = %.4f (%.2f%%)\n', p4, p4*100);
fprintf('  Step 5 (T1213     - Collection)     : P = %.4f (%.2f%%)\n', p5, p5*100);
fprintf('  Step 6 (T1041     - Exfiltration)   : P = %.4f (%.2f%%)\n', p6, p6*100);
fprintf('  Full Chain Theoretical Success Rate : P = %.4f (%.2f%%)\n\n', ...
    pTheorySuccess, pTheorySuccess*100);

%% 3. Run Monte Carlo Campaigns for System A and System B
fprintf('Running %d Monte Carlo trials for System A (Undefended)...\n', nTrials);
tic;
resA = run_campaign("System A", "none", P, PAX, G);
timeA = toc;
fprintf('System A completed in %.2f seconds (%.0f trials/sec).\n\n', timeA, nTrials/timeA);

fprintf('Running %d Monte Carlo trials for System B (Undefended)...\n', nTrials);
tic;
resB = run_campaign("System B", "none", P, PAX, G);
timeB = toc;
fprintf('System B completed in %.2f seconds (%.0f trials/sec).\n\n', timeB, nTrials/timeB);

%% 4. Format and Display Comparison Table
metricNames = [ ...
    "Campaign Success Rate (%)"; ...
    "Campaign Detection Rate (%)"; ...
    "Campaign Give-Up Rate (%)"; ...
    "Mean Campaign Dwell Time (h)"; ...
    "Lateral Movement Success Rate (%)"; ...
    "Mean Fake Gate Passes Accepted"; ...
    "Mean Records Exposed (All Trials)"; ...
    "Mean Records Exposed (On Breach)"; ...
    "Mean Items Exposed (All Trials)"; ...
    "Mean Items Exposed (On Breach)" ...
];

valsA = [ ...
    resA.successRate * 100; ...
    resA.detectionRate * 100; ...
    resA.giveUpRate * 100; ...
    resA.meanHours; ...
    mean(resA.latMoveSuccess) * 100; ...
    resA.meanFakePasses; ...
    resA.meanRecords; ...
    resA.meanRecordsOnSuccess; ...
    resA.meanItems; ...
    resA.meanItemsOnSuccess ...
];

valsB = [ ...
    resB.successRate * 100; ...
    resB.detectionRate * 100; ...
    resB.giveUpRate * 100; ...
    resB.meanHours; ...
    mean(resB.latMoveSuccess) * 100; ...
    resB.meanFakePasses; ...
    resB.meanRecords; ...
    resB.meanRecordsOnSuccess; ...
    resB.meanItems; ...
    resB.meanItemsOnSuccess ...
];

compTable = table(metricNames, valsA, valsB, ...
    'VariableNames', ["Metric", "System_A_Centralised", "System_B_SSI"]);

fprintf('--- System A vs System B Campaign Summary (%d Trials) ---\n', nTrials);
disp(compTable);

%% 5. Assertion Checks
fprintf('--- Running Assertion Checks ---\n');

% Check 1: System A success rate matches theoretical formula within sampling noise (tolerance = 0.05)
errA = abs(resA.successRate - pTheorySuccess);
assert(errA < 0.05, 'Check 1 Failed: System A success error %.4f exceeds 0.05.', errA);
fprintf('Check 1: System A success matches theoretical formula: OK (obs: %.2f%%, exp: %.2f%%, err: %.4f)\n', ...
    resA.successRate*100, pTheorySuccess*100, errA);

% Check 2: System B success rate matches theoretical formula within sampling noise (tolerance = 0.05)
errB = abs(resB.successRate - pTheorySuccess);
assert(errB < 0.05, 'Check 2 Failed: System B success error %.4f exceeds 0.05.', errB);
fprintf('Check 2: System B success matches theoretical formula: OK (obs: %.2f%%, exp: %.2f%%, err: %.4f)\n', ...
    resB.successRate*100, pTheorySuccess*100, errB);

% Check 3: Identity store records exposed contrast (System B < 35% of System A on breach)
recRatio = resB.meanRecordsOnSuccess / resA.meanRecordsOnSuccess;
assert(recRatio < 0.35, 'Check 3 Failed: Record reduction not significant (ratio: %.3f).', recRatio);
fprintf('Check 3: Record blast radius contrast at breach time (B << A) : OK (%.1f%% record reduction)\n', ...
    (1 - recRatio) * 100);

% Check 4: Sensitive items exposed contrast (System B < 20% of System A on breach)
itemRatio = resB.meanItemsOnSuccess / resA.meanItemsOnSuccess;
assert(itemRatio < 0.20, 'Check 4 Failed: Item reduction not significant (ratio: %.3f).', itemRatio);
fprintf('Check 4: Data items blast radius contrast at breach time      : OK (%.1f%% item reduction)\n', ...
    (1 - itemRatio) * 100);

% Check 5: Gate message spoofing contrast (System A accepts ~12+, System B accepts < 1.0)
assert(resA.meanFakePasses > 10.0, 'Check 5 Failed: System A fake passes too low.');
assert(resB.meanFakePasses < 1.0,  'Check 5 Failed: System B fake passes too high.');
fprintf('Check 5: Fake gate message spoofing contrast        : OK (Sys A: %.1f vs Sys B: %.2f passes)\n', ...
    resA.meanFakePasses, resB.meanFakePasses);

% Check 6: Mutually exclusive partition of outcomes (Success + Detected + GiveUp == 1)
assert(abs(resA.successRate + resA.detectionRate + resA.giveUpRate - 1.0) < 1e-10, ...
    'Check 6 Failed: System A outcomes do not sum to 1.0.');
assert(abs(resB.successRate + resB.detectionRate + resB.giveUpRate - 1.0) < 1e-10, ...
    'Check 6 Failed: System B outcomes do not sum to 1.0.');
fprintf('Check 6: Mutually exclusive outcome partitions       : OK\n');

% Check 7: Lateral movement prerequisite for gate manipulation
assert(all(resA.fakeGatePasses(~resA.latMoveSuccess) == 0), ...
    'Check 7 Failed: Fake passes occurred when lateral movement failed (Sys A).');
assert(all(resB.fakeGatePasses(~resB.latMoveSuccess) == 0), ...
    'Check 7 Failed: Fake passes occurred when lateral movement failed (Sys B).');
fprintf('Check 7: Gate manipulation lateral movement rule     : OK (0 passes on lateral failure)\n');

% Check 8: Zero records or items exposed on failed or detected campaigns
assert(all(resA.recordsExposed(~resA.success) == 0), 'Check 8 Failed: Non-zero records on failed campaign.');
assert(all(resA.itemsExposed(~resA.success) == 0),   'Check 8 Failed: Non-zero items on failed campaign.');
fprintf('Check 8: Zero records/items exposed on failed trials : OK\n');

fprintf('\nAll checks passed. Module 8 is working correctly.\n');

%% 6. Visualization Figure: Security & Blast Radius Comparison
fig = figure('Name', 'Module 8: APT campaign, System A vs B (undefended)', ...
             'NumberTitle', 'off', 'Color', 'w');

tl = tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Module 8: APT campaign, System A vs B (undefended)', ...
    'FontSize', 12, 'FontWeight', 'bold');

% ---- Tile 1: Attack outcomes ----
nexttile(1);
xCats1 = 1:3;
catLabels1 = {'Success Rate (%)', 'Detection Rate (%)', 'Fake Gate Passes'};
data1 = [ ...
    resA.successRate * 100, resB.successRate * 100; ...
    resA.detectionRate * 100, resB.detectionRate * 100; ...
    resA.meanFakePasses, resB.meanFakePasses ...
];
b1 = bar(xCats1, data1, 'grouped');
b1(1).FaceColor = [0.85, 0.33, 0.10]; % Amber: System A
b1(2).FaceColor = [0.00, 0.45, 0.74]; % Blue:  System B
grid on;
set(gca, 'XTick', xCats1, 'XTickLabel', catLabels1, 'FontSize', 9);
ylabel('Value / Percentage', 'FontWeight', 'bold');
title('Attack outcomes', 'FontSize', 11, 'FontWeight', 'bold');
legend({'System A (Centralised)', 'System B (SSI / DigiYatra)'}, 'Location', 'northeast');

% Value labels using XEndPoints / YEndPoints
for k = 1:2
    xEP = b1(k).XEndPoints;
    yEP = b1(k).YEndPoints;
    for i = 1:3
        val = yEP(i);
        if val > 5
            lbl = sprintf('%.1f', val);
        else
            lbl = sprintf('%.2f', val);
        end
        text(xEP(i), val + 1.5, lbl, 'HorizontalAlignment', 'center', ...
            'FontSize', 8, 'FontWeight', 'bold');
    end
end
ylim([0, max(data1(:)) * 1.28]);

% ---- Tile 2: Blast radius at breach time (values in thousands) ----
nexttile(2);
xCats2 = 1:2;
catLabels2 = {'Records Exposed', 'Data Items Exposed'};
data2_raw = [ ...
    resA.meanRecordsOnSuccess, resB.meanRecordsOnSuccess; ...
    resA.meanItemsOnSuccess,   resB.meanItemsOnSuccess ...
];
data2 = data2_raw / 1e3; % convert to thousands
b2 = bar(xCats2, data2, 'grouped');
b2(1).FaceColor = [0.85, 0.33, 0.10]; % Amber: System A
b2(2).FaceColor = [0.00, 0.45, 0.74]; % Blue:  System B
grid on;
set(gca, 'XTick', xCats2, 'XTickLabel', catLabels2, 'FontSize', 9);
ylabel('Count exposed (thousands)', 'FontWeight', 'bold');
title('Blast radius at breach time', 'FontSize', 11, 'FontWeight', 'bold');
legend({'System A (Centralised)', 'System B (SSI / DigiYatra)'}, 'Location', 'northwest');

% Value labels using XEndPoints / YEndPoints
for k = 1:2
    xEP = b2(k).XEndPoints;
    yEP = b2(k).YEndPoints;
    for i = 1:2
        val = yEP(i);
        lbl = sprintf('%.1fk', data2(i, k));
        text(xEP(i), val + max(data2(:)) * 0.03, lbl, 'HorizontalAlignment', 'center', ...
            'FontSize', 8, 'FontWeight', 'bold');
    end
end
ylim([0, max(data2(:)) * 1.22]);

fprintf('Figure opened: "Module 8: APT campaign, System A vs B (undefended)"\n');

%% ---- Save Figure to "figures" Folder ----
if ~exist('figures', 'dir')
    mkdir('figures');
end
drawnow;
exportgraphics(fig, fullfile('figures', 'verify_campaign_runner.png'), 'Resolution', 300);
