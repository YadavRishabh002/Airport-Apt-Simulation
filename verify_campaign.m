%% VERIFY_CAMPAIGN
% Verification script for Module 4: Campaign Definition (define_campaign.m)
%
% Tests:
%   1. Table type and row count (8 steps)
%   2. Required columns present and valid
%   3. Exact MITRE ATT&CK IDs match project specification
%   4. Success probabilities within valid range (0 < p <= 1)
%   5. Detection probabilities within valid range (0 <= detect < 1)
%   6. Mean step durations are strictly positive
%   7. Step 4 matches P.hop.* parameters and dwell time is verified
%
% Visualisation:
%   Plots a two-panel figure showing per-step probabilities and dwell times.

clear; clc; close all;

fprintf('=================================================================\n');
fprintf('  VERIFY_CAMPAIGN: Module 4 Test Runner\n');
fprintf('=================================================================\n\n');

%% 1. Load Parameters & Construct Campaign Table
fprintf('Loading parameters from config_params()...\n');
P = config_params();

fprintf('Calling define_campaign(P)...\n');
camp = define_campaign(P);

%% 2. Display Formatted Campaign Table
fprintf('\n--- MITRE ATT&CK Campaign Steps ---\n');
disp(camp(:, {'StepNum', 'AttackID', 'Name', 'SuccessProb', 'DetectProb', 'MeanHours', 'D3FEND_Counter'}));

%% 3. Run Assertion Checks
fprintf('\n--- Running Assertion Checks ---\n');

% Check 1: Table structure and row count
assert(istable(camp), 'Check 1 Failed: Output must be a MATLAB table.');
assert(height(camp) == 8, 'Check 1 Failed: Expected exactly 8 steps, got %d.', height(camp));
fprintf('Check 1: Table type and row count (8 rows)        : OK\n');

% Check 2: Required columns present
requiredCols = {'StepNum', 'Name', 'Stage', 'Tactic', 'AttackID', ...
                'TechniqueName', 'SuccessProb', 'DetectProb', ...
                'MeanHours', 'IsMainCampaign', 'D3FEND_Counter', 'NIST_CSF'};
for k = 1:numel(requiredCols)
    assert(ismember(requiredCols{k}, camp.Properties.VariableNames), ...
        'Check 2 Failed: Column "%s" missing.', requiredCols{k});
end
fprintf('Check 2: All 12 required columns present          : OK\n');

% Check 3: Exact MITRE ATT&CK IDs
expectedIDs = ["T1566.001"; "T1078"; "T1046"; "T1021"; "T1213"; "T1041"; "T1565.002"; "T1499"];
assert(isequal(camp.AttackID, expectedIDs), ...
    'Check 3 Failed: MITRE ATT&CK IDs do not match project specification.');
fprintf('Check 3: MITRE ATT&CK IDs match spec exactly      : OK\n');

% Check 4: Success probabilities
assert(all(camp.SuccessProb > 0 & camp.SuccessProb <= 1), ...
    'Check 4 Failed: Success probabilities must be in range (0, 1].');
fprintf('Check 4: Success probabilities in range (0, 1]    : OK\n');

% Check 5: Detection probabilities
assert(all(camp.DetectProb >= 0 & camp.DetectProb < 1), ...
    'Check 5 Failed: Detection probabilities must be in range [0, 1).');
fprintf('Check 5: Detection probabilities in range [0, 1)  : OK\n');

% Check 6: Mean hours strictly positive
assert(all(camp.MeanHours > 0), ...
    'Check 6 Failed: Step mean hours must be strictly positive.');
fprintf('Check 6: Step dwell times strictly positive       : OK\n');

% Check 7: Parameter consistency with config_params
assert(camp.SuccessProb(4) == P.hop.p, 'Check 7 Failed: Step 4 SuccessProb != P.hop.p.');
assert(camp.DetectProb(4) == P.hop.detect, 'Check 7 Failed: Step 4 DetectProb != P.hop.detect.');
assert(camp.MeanHours(4) == P.hop.hours, 'Check 7 Failed: Step 4 MeanHours != P.hop.hours.');
fprintf('Check 7: Parameter consistency with config_params : OK\n');

mainHours = sum(camp.MeanHours(camp.IsMainCampaign));
fprintf('\nMain exfiltration chain dwell time (Steps 1..6): %.1f hours (approx %.1f days)\n', ...
    mainHours, mainHours / 24);

fprintf('\nAll checks passed. Module 4 is working correctly.\n');

%% 4. Visualisation
fig = figure('Name', 'APT Campaign: Step Probabilities and Latencies', ...
             'Color', 'w', 'Position', [100, 100, 950, 480]);

% Subplot 1: Success vs Detection Probabilities
subplot(1, 2, 1);
x = 1:height(camp);
probs = [camp.SuccessProb, camp.DetectProb];
b = bar(x, probs, 'grouped');
b(1).FaceColor = [0.85, 0.33, 0.10]; % Amber/Red: Attacker Success
b(2).FaceColor = [0.00, 0.45, 0.74]; % Blue: Defender Detection
grid on;
set(gca, 'XTick', x, 'XTickLabel', camp.AttackID, 'XTickLabelRotation', 45, 'FontSize', 9);
xlabel('MITRE ATT&CK Technique ID', 'FontWeight', 'bold');
ylabel('Probability per Attempt', 'FontWeight', 'bold');
title('Per-Attempt Probabilities (Undefended)', 'FontSize', 11);
legend({'Success Probability', 'Detection Probability'}, 'Location', 'northwest');
ylim([0, 1.05]);

% Subplot 2: Mean Dwell / Duration per Step
subplot(1, 2, 2);
b2 = bar(x, camp.MeanHours, 'FaceColor', [0.47, 0.67, 0.19]);
grid on;
set(gca, 'XTick', x, 'XTickLabel', camp.AttackID, 'XTickLabelRotation', 45, 'FontSize', 9);
xlabel('MITRE ATT&CK Technique ID', 'FontWeight', 'bold');
ylabel('Mean Duration (Hours)', 'FontWeight', 'bold');
title('Mean Execution Duration (Hours per Attempt)', 'FontSize', 11);
ylim([0, max(camp.MeanHours) * 1.25]);

% Annotate main chain vs side branches
for i = 1:height(camp)
    text(x(i), camp.MeanHours(i) + 0.3, sprintf('%.1fh', camp.MeanHours(i)), ...
        'HorizontalAlignment', 'center', 'FontSize', 8, 'FontWeight', 'bold');
end

fprintf('Figure opened: "APT Campaign: Step Probabilities and Latencies"\n');

%% ---- Save Figure to "figures" Folder ----
if ~exist('figures', 'dir')
    mkdir('figures');
end
drawnow;
exportgraphics(fig, fullfile('figures', 'verify_campaign.png'), 'Resolution', 300);
