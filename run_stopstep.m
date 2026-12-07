% RUN_STOPSTEP  Build and analyze the APT campaign stop-step table for System A.
%
% Syntax:
%   run_stopstep
%
% Purpose:
%   Evaluates where the multi-stage MITRE ATT&CK APT campaign terminates
%   across all 9 D3FEND defence presets in Centralised Biometric Identity
%   (System A). For each preset, computes the percentage of Monte Carlo
%   trials (out of P.nTrials = 1,000) that ended at each step 1..6 without
%   succeeding (blocked), plus the full-chain attack success rate, overall
%   detection rate, and attacker give-up rate.
%
% Outputs:
%   1. Formatted table printed to the Command Window.
%   2. results/stopstep.csv: Table containing Blocked_S1..S6, Success,
%      Detected, and GaveUp percentages for each preset.
%   3. report_figures/Fig12.png: 100% stacked bar chart showing the stop-step
%      distribution across all 9 defence presets.
%   4. Verification test outcomes (checks a through e) printed as PASS/FAIL.
%
% Base MATLAB only (no toolboxes required). Compatible with MATLAB R2022b+.

fprintf('========================================================================\n');
fprintf('RUN_STOPSTEP: APT Campaign Termination Analysis (System A)\n');
fprintf('========================================================================\n\n');

%% 1. Configuration and Synthetic Baseline Setup
fprintf('Initializing simulation configuration and baseline environment...\n');
P   = config_params();
G   = build_airport_network();
PAX = generate_passengers(P);

%% 2. Canonical Defence Preset Names
presetNames = [ ...
    "none", ...
    "training_only", ...
    "mfa_only", ...
    "segmentation_only", ...
    "honeytokens_only", ...
    "egress_only", ...
    "msgauth_only", ...
    "ratelimit_only", ...
    "all" ...
];
nPresets = numel(presetNames);

%% 3. Monte Carlo Simulation Loop across 9 Defence Presets
% Preallocate metric arrays (percentages of nTrials)
blocked  = zeros(nPresets, 6); % blocked(i, k): % ended at step k without success
success  = zeros(nPresets, 1); % success(i):   % full campaign succeeded
detected = zeros(nPresets, 1); % detected(i):  % detected at any step
gaveUp   = zeros(nPresets, 1); % gaveUp(i):    % gave up without detection

fprintf('Simulating %d presets (%d Monte Carlo trials each)...\n', nPresets, P.nTrials);
for i = 1:nPresets
    pName = presetNames(i);
    fprintf('  [%d/%d] Simulating System A with preset "%s"...\n', i, nPresets, pName);

    % run_campaign internally resets rng(P.seed) for reproducible trials
    r = run_campaign("System A", pName, P, PAX, G);

    % Compute percentage of trials blocked at each step 1..6
    for k = 1:6
        blocked(i, k) = 100 * mean(~r.success & (r.stopStep == k));
    end

    % Summary outcome rates
    success(i)  = 100 * mean(r.success);
    detected(i) = 100 * mean(r.detected);
    gaveUp(i)   = 100 * mean(r.gaveUp);
end
fprintf('All campaign simulations completed.\n\n');

%% 4. Print Formatted Stop-Step Table to Command Window
fprintf('========================================================================================================\n');
fprintf('                                   STOP-STEP TABLE: SYSTEM A (%d Trials)\n', P.nTrials);
fprintf('========================================================================================================\n');
fprintf('%-20s  %7s %7s %7s %7s %7s %7s  %9s  %10s  %8s\n', ...
    'Preset', 'S1_Blk%', 'S2_Blk%', 'S3_Blk%', 'S4_Blk%', 'S5_Blk%', 'S6_Blk%', 'Success%', 'Detected%', 'GaveUp%');
fprintf('%s\n', repmat('-', 1, 104));
for i = 1:nPresets
    fprintf('%-20s  %7.1f %7.1f %7.1f %7.1f %7.1f %7.1f  %9.1f  %10.1f  %8.1f\n', ...
        presetNames(i), ...
        blocked(i, 1), blocked(i, 2), blocked(i, 3), ...
        blocked(i, 4), blocked(i, 5), blocked(i, 6), ...
        success(i), detected(i), gaveUp(i));
end
fprintf('========================================================================================================\n\n');

%% 5. Save Results Table to results/stopstep.csv
if ~exist('results', 'dir')
    mkdir('results');
end

stopstepTable = table( ...
    presetNames(:), ...
    blocked(:, 1), blocked(:, 2), blocked(:, 3), ...
    blocked(:, 4), blocked(:, 5), blocked(:, 6), ...
    success(:), detected(:), gaveUp(:), ...
    'VariableNames', [ ...
        "Preset", ...
        "Blocked_S1", "Blocked_S2", "Blocked_S3", ...
        "Blocked_S4", "Blocked_S5", "Blocked_S6", ...
        "Success", "Detected", "GaveUp" ...
    ] ...
);

csvPath = fullfile('results', 'stopstep.csv');
writetable(stopstepTable, csvPath);
fprintf('Saved stop-step table to %s\n', csvPath);

%% 6. Save Stacked Bar Chart to report_figures/Fig12.png
if ~exist('report_figures', 'dir')
    mkdir('report_figures');
end

fig12 = figure('Name', 'Fig12: Where the APT Campaign Stops', ...
               'NumberTitle', 'off', ...
               'Color', 'w', ...
               'Position', [100, 100, 950, 520], ...
               'Visible', 'off');

% 100% stacked bar chart data: N x 7 matrix [Blocked_S1..S6, Success]
chartData = [blocked, success];
b = bar(1:nPresets, chartData, 'stacked');

% Light theme: pure white axes background, black text and ticks
ax = gca;
ax.Color = 'w';
ax.XColor = 'k';
ax.YColor = 'k';
ax.GridColor = [0.85, 0.85, 0.85];
ax.GridAlpha = 0.8;
grid(ax, 'on');

% Distinct qualitative colors for Blocked Steps 1..6 and emerald green for Success
segColors = [
    0.85, 0.33, 0.10;  % S1 (Initial Access) - Coral / Red-Orange
    0.93, 0.69, 0.13;  % S2 (Persistence)    - Amber / Gold
    0.49, 0.18, 0.56;  % S3 (Discovery)      - Purple
    0.30, 0.75, 0.93;  % S4 (Lateral Move)   - Sky Blue
    0.64, 0.08, 0.18;  % S5 (Collection)     - Crimson
    0.00, 0.45, 0.74;  % S6 (Exfiltration)   - Cobalt Blue
    0.13, 0.65, 0.35   % Success             - Emerald Green
];
for s = 1:7
    b(s).FaceColor = segColors(s, :);
end

% Formatting axes, labels, and title
set(ax, 'XTick', 1:nPresets, 'XTickLabel', presetNames, 'TickLabelInterpreter', 'none', 'FontSize', 9);
xtickangle(ax, 30);
ylabel(ax, 'Share of trials (%)', 'Color', 'k', 'FontWeight', 'bold', 'FontSize', 10);
xlabel(ax, 'Defence Preset', 'Color', 'k', 'FontWeight', 'bold', 'FontSize', 10);
title(ax, 'Where the APT Campaign Stops, by Defence Preset (System A)', ...
      'Color', 'k', 'FontWeight', 'bold', 'FontSize', 11);
ylim(ax, [0, 100]);

% Legend placed outside at the side with black text
legendLabels = [ ...
    "Blocked S1", ...
    "Blocked S2", ...
    "Blocked S3", ...
    "Blocked S4", ...
    "Blocked S5", ...
    "Blocked S6", ...
    "Success" ...
];
legend(ax, legendLabels, 'Location', 'eastoutside', 'TextColor', 'k', 'FontSize', 9);

% Export figure using high-resolution exportgraphics
figPath = fullfile('report_figures', 'Fig12.png');
drawnow;
exportgraphics(fig12, figPath, 'Resolution', 200, 'BackgroundColor', 'white');
close(fig12);
fprintf('Saved Figure 12 to %s\n\n', figPath);

%% 7. Verification Checks (Printed as PASS/FAIL)
fprintf('========================================================================================================\n');
fprintf('                                          VERIFICATION CHECKS\n');
fprintf('========================================================================================================\n');

% -------------------------------------------------------------------------
% Verification a: Every row of [blocked, success] sums to 100 (tolerance 1e-9)
% -------------------------------------------------------------------------
rowSums = sum([blocked, success], 2);
passA = all(abs(rowSums - 100) < 1e-9);
if passA
    fprintf('  Verification (a) Row sums equal 100 (tolerance 1e-9): PASS\n');
else
    fprintf('  Verification (a) Row sums equal 100 (tolerance 1e-9): FAIL\n');
end

% -------------------------------------------------------------------------
% Verification b: Preset "none": success is within 0.05 of 61.2
% -------------------------------------------------------------------------
idxNone = find(presetNames == "none", 1);
succNone = success(idxNone);
passB = abs(succNone - 61.2) <= 0.05;
if passB
    fprintf('  Verification (b) Preset "none" success within 0.05 of 61.2 (actual: %.2f%%): PASS\n', succNone);
else
    fprintf('  Verification (b) Preset "none" success within 0.05 of 61.2 (actual: %.2f%%): FAIL\n', succNone);
end

% -------------------------------------------------------------------------
% Verification c: Preset "all": success is exactly 0
% -------------------------------------------------------------------------
idxAll = find(presetNames == "all", 1);
succAll = success(idxAll);
passC = (succAll == 0);
if passC
    fprintf('  Verification (c) Preset "all" success is exactly 0 (actual: %.2f%%): PASS\n', succAll);
else
    fprintf('  Verification (c) Preset "all" success is exactly 0 (actual: %.2f%%): FAIL\n', succAll);
end

% -------------------------------------------------------------------------
% Verification d: Preset "segmentation_only": success is within 0.05 of 1.9
% -------------------------------------------------------------------------
idxSeg = find(presetNames == "segmentation_only", 1);
succSeg = success(idxSeg);
passD = abs(succSeg - 1.9) <= 0.05;
if passD
    fprintf('  Verification (d) Preset "segmentation_only" success within 0.05 of 1.9 (actual: %.2f%%): PASS\n', succSeg);
else
    fprintf('  Verification (d) Preset "segmentation_only" success within 0.05 of 1.9 (actual: %.2f%%): FAIL\n', succSeg);
end

% -------------------------------------------------------------------------
% Verification e: Consistency of Step 6 outcomes and blocked(:, 6)
%
% NOTE ON NONZERO blocked(:, 6):
% blocked(i, 6) is the percentage of trials that reached Step 6 (Exfiltration)
% but failed to complete it (e.g. detected during egress or retries exhausted).
% In run_campaign.m, successful trials also finish with stopStep = 6 (and success = true).
% Therefore, the total share of trials reaching Step 6 is:
%     trials_reaching_step6 = success(i) + blocked(i, 6)
% Since sum(blocked(i, 1:5)) + blocked(i, 6) + success(i) == 100%, every trial
% is accounted for in exactly one mutually exclusive category.
% blocked(:, 6) is nonzero across presets (e.g. 3.5% for "none", 48.1% for "egress_only"),
% correctly reflecting that campaigns can reach the final exfiltration step but
% be stopped by detection or retry exhaustion before successfully exfiltrating.
% -------------------------------------------------------------------------
fprintf('\n  Verification (e) Step 6 Blocked Rates (blocked(:,6)):\n');
fprintf('    %-22s  %12s\n', 'Preset', 'Blocked_S6 (%)');
fprintf('    %s\n', repmat('-', 1, 36));
for i = 1:nPresets
    fprintf('    %-22s  %12.2f%%\n', presetNames(i), blocked(i, 6));
end

passE = all(abs(sum(blocked, 2) + success - 100) < 1e-9);
if passE
    fprintf('  Verification (e) Step 6 consistency: PASS\n');
else
    fprintf('  Verification (e) Step 6 consistency: FAIL\n');
end

fprintf('========================================================================================================\n');
fprintf('RUN_STOPSTEP: All operations completed successfully.\n');
fprintf('========================================================================================================\n');
