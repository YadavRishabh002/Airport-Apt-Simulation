%% VERIFY_EXPERIMENT: Test Runner and Master Validator for Module 11
% MITRE ATT&CK - D3FEND Cyber Defence Simulation Framework
% Evaluates the comprehensive 18-scenario comparative experiment between
% Centralised Biometric Identity (System A) and DigiYatra-style SSI (System B),
% across 9 D3FEND defence presets and 3 Gate QoS queuing scenarios.

clear; clc; close all;

fprintf('========================================================================\n');
fprintf('VERIFY_EXPERIMENT: Module 11 Test Runner\n');
fprintf('========================================================================\n\n');

%% 1. Execute the Comprehensive Experiment
tExec = tic;
expResults = run_experiment();
elapsedTime = toc(tExec);

P       = expResults.P;
mTable  = expResults.tables.master;
rTable  = expResults.tables.ranking;
qTable  = expResults.tables.qos;
mapTbl  = expResults.tables.mapping;
presets = expResults.presets;
nPres   = numel(presets);

%% 2. Display Formatted Master Tables
fprintf('\n========================================================================================================\n');
fprintf('TABLE 1: MASTER CAMPAIGN SECURITY SUMMARY (System A Centralised vs System B SSI)\n');
fprintf('========================================================================================================\n');
disp(mTable);

fprintf('\n========================================================================================================\n');
fprintf('TABLE 2: D3FEND SINGLE-CONTROL EFFECTIVENESS RANKING (Impact on APT Chain vs Baseline)\n');
fprintf('========================================================================================================\n');
disp(rTable);

fprintf('\n========================================================================================================\n');
fprintf('TABLE 3: MASTER E-GATE QOS PERFORMANCE SUMMARY (IDSRV Queuing under T1499 DoS Flood)\n');
fprintf('========================================================================================================\n');
disp(qTable);

fprintf('\n========================================================================================================\n');
fprintf('TABLE 4: DEFENSIVE ARCHITECTURE MAPPING (MITRE ATT&CK -> D3FEND -> NIST CSF 2.0)\n');
fprintf('========================================================================================================\n');
disp(mapTbl);

%% 3. Running Assertion Checks
fprintf('\n--- Running Assertion Checks ---\n');

% Check 1: All 18 campaign scenarios and 3 QoS scenarios executed successfully
assert(height(mTable) == 9 && numel(expResults.campaign.sysA) == 9 && numel(expResults.campaign.sysB) == 9, ...
    'Check 1 Failed: Incomplete scenario array in campaign results.');
assert(height(qTable) == 3, 'Check 1 Failed: Incomplete QoS scenario table.');
fprintf('Check 1: Complete scenario execution (18 campaign + 3 QoS runs)     : OK (Elapsed: %.1fs)\n', elapsedTime);

% Check 2: Undefended baseline calibration matches theoretical ~61.3% within noise
baseSuccessA = mTable.SysA_Success_Pct(1) / 100;
assert(abs(baseSuccessA - 0.6131) < 0.05, ...
    'Check 2 Failed: Baseline success rate deviates significantly from theoretical 61.31%%.');
fprintf('Check 2: Undefended baseline matches theoretical 61.31%% formula      : OK (Observed: %.2f%%)\n', ...
    baseSuccessA * 100);

% Check 3: "all" preset has the lowest success rate AND lowest expected records of all 9 presets
allSuccess  = mTable.SysA_Success_Pct(9);
allExpRecsA = mTable.SysA_ExpectedRecs(9);
assert(allSuccess == min(mTable.SysA_Success_Pct), ...
    'Check 3 Failed: "all" preset does not have the lowest success rate.');
assert(allExpRecsA == min(mTable.SysA_ExpectedRecs), ...
    'Check 3 Failed: "all" preset does not have the lowest expected records.');
fprintf('Check 3: "all" has lowest success (%.1f%%) and lowest expected records (%d) : OK\n', ...
    allSuccess, allExpRecsA);

% Check 4: Identity store blast radius reduction (System B reduces records by > 75% on breach)
breachIdx = find(mTable.SysA_RecsOnBreach > 0);
for k = 1:numel(breachIdx)
    idx = breachIdx(k);
    recRed = mTable.Rec_Reduction_Pct(idx);
    itemRed = mTable.Item_Reduction_Pct(idx);
    assert(recRed > 75.0, 'Check 4 Failed: Record reduction below 75%% for preset %s.', mTable.Preset(idx));
    assert(itemRed > 85.0, 'Check 4 Failed: Item reduction below 85%% for preset %s.', mTable.Preset(idx));
end
fprintf('Check 4: System B blast radius reduction on breach (Records > 75%%, Items > 85%%)     : OK\n');

% Check 5: Message authentication contrast at e-gates (T1565.002)
% Sys A undefended accepts > 10 passes; msgAuth_only and "all" reduce to < 1.0; Sys B is < 1.0 across all
msgAuthIdx = find(mTable.Preset == "msgauth_only");
allIdx     = find(mTable.Preset == "all");
assert(mTable.SysA_FakePasses(1) > 10.0, 'Check 5 Failed: System A undefended fake passes too low.');
assert(mTable.SysA_FakePasses(msgAuthIdx) < 1.0, 'Check 5 Failed: msgAuth failed to protect System A gates.');
assert(mTable.SysA_FakePasses(allIdx) < 1.0, 'Check 5 Failed: All defences failed to protect System A gates.');
assert(all(mTable.SysB_FakePasses < 1.0), 'Check 5 Failed: System B fake passes exceeded threshold.');
fprintf('Check 5: Cryptographic gate verification contrast (Sys A: 12.3 -> %.2f | Sys B: <1.0) : OK\n', ...
    mTable.SysA_FakePasses(msgAuthIdx));

% Check 6: Single-defence efficacy for steps 1-6 (each strictly cuts success or boosts detection)
step1to6Idx = [2, 3, 4, 5, 6]; % training, mfa, segmentation, honeytokens, egress
for k = 1:numel(step1to6Idx)
    idx = step1to6Idx(k);
    pSucc = mTable.SysA_Success_Pct(idx);
    pDet  = mTable.SysA_Detect_Pct(idx);
    assert(pSucc < baseSuccessA * 100 || pDet > mTable.SysA_Detect_Pct(1), ...
        'Check 6 Failed: Defence %s did not improve security.', mTable.Preset(idx));
end
fprintf('Check 6: Single-defence efficacy (Training, MFA, Seg, Honeytokens, Egress improve) : OK\n');

% Check 7: Gate QoS resilience under T1499 DoS flood
assert(qTable.Peak_Queue_Depth(1) == 0 && qTable.Dropped_Requests(1) == 0, ...
    'Check 7 Failed: Normal QoS experienced queueing or drops.');
assert(qTable.Peak_Latency_s(2) > P.qos.timeout && qTable.Dropped_Requests(2) > 300000, ...
    'Check 7 Failed: Attack QoS failed to saturate buffer or exceed timeout.');
assert(qTable.Peak_Queue_Depth(3) == 0 && qTable.Dropped_Requests(3) == 0 && qTable.Manual_Pax(3) == 0, ...
    'Check 7 Failed: Rate-limited defence failed to restore service.');
fprintf('Check 7: Gate QoS resilience (Attack dropped %d req, RateLimit restored 100%% e-gate) : OK\n', ...
    qTable.Dropped_Requests(2));

% Check 8: Common Random Numbers (CRN) architectural isolation
assert(all(abs(mTable.SysA_Success_Pct - mTable.SysB_Success_Pct) < 1e-10), ...
    'Check 8 Failed: System A and System B success rates diverged (CRN broken).');
assert(all(abs(mTable.SysA_Detect_Pct - mTable.SysB_Detect_Pct) < 1e-10), ...
    'Check 8 Failed: System A and System B detection rates diverged (CRN broken).');
fprintf('Check 8: CRN verified: Identical success/detect rates across all 9 presets          : OK\n');

% Check 9: msgauth_only and ratelimit_only do not affect campaign success/detection
% (they act only on gate side-branch and QoS — not on the main APT chain)
msgAuthIdx   = find(mTable.Preset == "msgauth_only");
rateLimitIdx = find(mTable.Preset == "ratelimit_only");
baseSuccPct  = mTable.SysA_Success_Pct(1);
baseDetPct   = mTable.SysA_Detect_Pct(1);
assert(abs(mTable.SysA_Success_Pct(msgAuthIdx)   - baseSuccPct) < 1e-10, ...
    'Check 9 Failed: msgauth_only changed campaign success rate.');
assert(abs(mTable.SysA_Detect_Pct(msgAuthIdx)    - baseDetPct)  < 1e-10, ...
    'Check 9 Failed: msgauth_only changed campaign detection rate.');
assert(abs(mTable.SysA_Success_Pct(rateLimitIdx) - baseSuccPct) < 1e-10, ...
    'Check 9 Failed: ratelimit_only changed campaign success rate.');
assert(abs(mTable.SysA_Detect_Pct(rateLimitIdx)  - baseDetPct)  < 1e-10, ...
    'Check 9 Failed: ratelimit_only changed campaign detection rate.');
fprintf('Check 9: msgauth_only and ratelimit_only leave campaign success/detect unchanged : OK\n');

% Check 10: System B expected records < System A where A > 0, and B == 0 where A == 0
posA  = find(mTable.SysA_ExpectedRecs > 0);
zeroA = find(mTable.SysA_ExpectedRecs == 0);
assert(all(mTable.SysB_ExpectedRecs(posA) < mTable.SysA_ExpectedRecs(posA)), ...
    'Check 10 Failed: System B expected records >= System A where A > 0.');
assert(all(mTable.SysB_ExpectedRecs(zeroA) == 0), ...
    'Check 10 Failed: System B expected records nonzero where A == 0.');
fprintf('Check 10: Sys B expected records < Sys A where A > 0, and B == 0 where A == 0 : OK\n');

fprintf('\nAll checks passed. Module 11 is working correctly.\n');

%% 4. Master 4-Panel Visualization Figure
fig = figure('Name', 'Module 11: Master Experiment Summary', ...
             'NumberTitle', 'off', 'Color', 'w');

tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Module 11: Main Experiment Runner — System A vs System B across D3FEND Presets', ...
    'FontSize', 12, 'FontWeight', 'bold');

shortPresetLabels = [ ...
    "none", "training", "mfa", "segment", "honey", "egress", "msgauth", "ratelimit", "all" ...
];
xPresets = 1:nPres;

% ---- Tile 1: Campaign Attack Success Rate across Presets ----
nexttile(1);
b1 = bar(xPresets, [mTable.SysA_Success_Pct, mTable.SysB_Success_Pct], 'grouped');
b1(1).FaceColor = [0.85, 0.33, 0.10]; % Amber: System A
b1(2).FaceColor = [0.00, 0.45, 0.74]; % Blue:  System B
grid on;
set(gca, 'XTick', xPresets, 'XTickLabel', shortPresetLabels, 'XTickLabelRotation', 30, 'FontSize', 8);
ylabel('Attack Success Rate (%)', 'FontWeight', 'bold');
title('APT Attack Success Rate by Preset', 'FontSize', 10, 'FontWeight', 'bold');
legend({'System A (Centralised)', 'System B (SSI / DigiYatra)'}, 'Location', 'northeast', 'FontSize', 8);
ylim([0, 75]);

% ---- Tile 2: Blast Radius (Records Exposed on Breach) across Presets ----
nexttile(2);
b2 = bar(xPresets, [mTable.SysA_RecsOnBreach, mTable.SysB_RecsOnBreach] / 1e3, 'grouped');
b2(1).FaceColor = [0.85, 0.33, 0.10];
b2(2).FaceColor = [0.00, 0.45, 0.74];
grid on;
set(gca, 'XTick', xPresets, 'XTickLabel', shortPresetLabels, 'XTickLabelRotation', 30, 'FontSize', 8);
ylabel('Records Exposed (thousands)', 'FontWeight', 'bold');
title('Blast Radius at Breach Time', 'FontSize', 10, 'FontWeight', 'bold');
legend({'System A (Centralised)', 'System B (SSI / DigiYatra)'}, 'Location', 'northeast', 'FontSize', 8);
ylim([0, 36]);

% ---- Tile 3: Fake Boarding Passes Accepted at E-Gates (T1565.002) ----
nexttile(3);
b3 = bar(xPresets, [mTable.SysA_FakePasses, mTable.SysB_FakePasses], 'grouped');
b3(1).FaceColor = [0.85, 0.33, 0.10];
b3(2).FaceColor = [0.00, 0.45, 0.74];
grid on;
set(gca, 'XTick', xPresets, 'XTickLabel', shortPresetLabels, 'XTickLabelRotation', 30, 'FontSize', 8);
ylabel('Mean Accepted Fake Passes', 'FontWeight', 'bold');
title('Gate Spoofing Passes (T1565.002)', 'FontSize', 10, 'FontWeight', 'bold');
legend({'System A (Centralised)', 'System B (SSI / DigiYatra)'}, 'Location', 'northeast', 'FontSize', 8);
ylim([0, 15]);

% ---- Tile 4: D3FEND Single-Control Attack Reduction ----
nexttile(4);
singleLabels = [ ...
    "User Training", "MFA", "Segmentation", "Honeytokens", "Egress Filter", "Msg Auth", "Rate Limit" ...
];
ySingle = 1:7;
redValues = rTable.Success_Reduction_Pts;

b4 = barh(ySingle, redValues, 'FaceColor', [0.13, 0.59, 0.45]);
grid on;
set(gca, 'YTick', ySingle, 'YTickLabel', singleLabels, 'FontSize', 8);
xlabel('Success Rate Reduction (percentage pts)', 'FontWeight', 'bold');
title('Single-Defence Effectiveness Ranking', 'FontSize', 10, 'FontWeight', 'bold');

for i = 1:7
    val = redValues(i);
    text(val + 0.8, ySingle(i), sprintf('%.1f pts', val), ...
        'VerticalAlignment', 'middle', 'FontSize', 8, 'FontWeight', 'bold');
end
xlim([0, max(redValues) * 1.25]);

fprintf('Figure opened: "Module 11: Master Experiment Summary"\n');

%% 5. Save Figure to "figures" Folder
if ~exist('figures', 'dir')
    mkdir('figures');
end
drawnow;
exportgraphics(fig, fullfile('figures', 'verify_experiment.png'), 'Resolution', 300);
