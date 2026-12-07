%% VERIFY_DEFENCE_SETS: Test Runner and Validator for Module 10
% MITRE ATT&CK - D3FEND Cyber Defence Simulation Framework
% Verifies defence_sets.m presets, switch mappings, and error handling.

clear; clc; close all;

fprintf('========================================================================\n');
fprintf('VERIFY_DEFENCE_SETS: Module 10 Test Runner\n');
fprintf('========================================================================\n\n');

%% 1. Query All Canonical Presets
[~, allPresets] = defence_sets();
nPresets = numel(allPresets);
expectedFields = ["userTraining", "mfa", "segmentation", ...
                  "honeytokens", "egressFilter", "msgAuth", "rateLimit"];
nFields = numel(expectedFields);

fprintf('Retrieved %d canonical defence presets from defence_sets().\n', nPresets);
fprintf('Evaluating each preset across all %d D3FEND switches...\n\n', nFields);

%% 2. Evaluate Every Preset
matrixState = false(nPresets, nFields);
displayTable = cell(nPresets, nFields);
activeCounts = zeros(nPresets, 1);

for i = 1:nPresets
    pName = allPresets(i);
    def = defence_sets(pName);
    
    for j = 1:nFields
        fName = expectedFields(j);
        val = def.(fName);
        matrixState(i, j) = val;
        if val
            displayTable{i, j} = "ON";
        else
            displayTable{i, j} = "OFF";
        end
    end
    activeCounts(i) = sum(matrixState(i, :));
end

%% 3. Construct and Display Summary Table
presetCol = allPresets(:);
T = table(presetCol, ...
    string(displayTable(:, 1)), ...
    string(displayTable(:, 2)), ...
    string(displayTable(:, 3)), ...
    string(displayTable(:, 4)), ...
    string(displayTable(:, 5)), ...
    string(displayTable(:, 6)), ...
    string(displayTable(:, 7)), ...
    activeCounts, ...
    'VariableNames', ["Preset", expectedFields, "ActiveCount"]);

fprintf('--- D3FEND Defence Presets Configuration Table ---\n');
disp(T);

%% 4. ATT&CK - D3FEND - NIST CSF Reference Mapping Table
fprintf('\n--- Defensive Architecture Mapping Reference ---\n');
mapTable = table(...
    ["userTraining"; "mfa"; "segmentation"; "honeytokens"; "egressFilter"; "msgAuth"; "rateLimit"], ...
    ["T1566.001 (Initial Access)"; "T1078 (Persistence)"; "T1021 (Lateral Movement)"; ...
     "T1213 (Collection)"; "T1041 (Exfiltration)"; "T1565.002 (Gate Manipulation)"; "T1499 (Gate DoS)"], ...
    ["User Training / Email Analysis"; "Multi-factor Authentication"; "Network Isolation"; ...
     "Decoy Object (Honeytokens)"; "Outbound Traffic Filtering"; ...
     "Message Authentication (Signed Credentials)"; "Inbound Traffic Filtering (Rate Limiting)"], ...
    ["Protect"; "Protect"; "Protect"; "Detect"; "Detect / Respond"; "Protect"; "Respond / Recover"], ...
    ["P.def.trainingPFactor, DetectUp"; "P.def.mfaP"; "P.def.fwHopP, Detect"; ...
     "P.def.honeyDetect"; "P.def.egressPFactor, Detect"; "P.forgeProbB vs acceptProbA"; "P.qos.perSourceCap"], ...
    'VariableNames', ["DefenceSwitch", "TargetATT_CK", "D3FEND_Technique", "NIST_CSF", "ConfigParameter"]);
disp(mapTable);

%% 5. Assertion Checks
fprintf('\n--- Running Assertion Checks ---\n');

% Check 1: "none" preset is completely undefended (all 7 switches false)
defNone = defence_sets("none");
valsNone = cellfun(@(f) defNone.(f), cellstr(expectedFields));
assert(all(~valsNone), 'Check 1 Failed: "none" preset must have all switches OFF.');
fprintf('Check 1: "none" preset has all switches OFF (0/7 active)     : OK\n');

% Check 2: "all" preset is fully defended (all 7 switches true)
defAll = defence_sets("all");
valsAll = cellfun(@(f) defAll.(f), cellstr(expectedFields));
assert(all(valsAll), 'Check 2 Failed: "all" preset must have all switches ON.');
fprintf('Check 2: "all" preset has all switches ON (7/7 active)       : OK\n');

% Check 3: Every single-defence preset has exactly 1 switch ON
singlePresets = allPresets(2:end-1); % presets between "none" and "all"
for k = 1:numel(singlePresets)
    sp = singlePresets(k);
    defSP = defence_sets(sp);
    v = cellfun(@(f) defSP.(f), cellstr(expectedFields));
    assert(sum(v) == 1, 'Check 3 Failed: Preset %s must have exactly 1 switch ON, got %d.', sp, sum(v));
end
fprintf('Check 3: All 7 single presets have exactly 1 switch ON       : OK\n');

% Check 4: Each single preset activates its specific intended switch
assert(defence_sets("training_only").userTraining == true, 'training_only check failed');
assert(defence_sets("mfa_only").mfa == true, 'mfa_only check failed');
assert(defence_sets("segmentation_only").segmentation == true, 'segmentation_only check failed');
assert(defence_sets("honeytokens_only").honeytokens == true, 'honeytokens_only check failed');
assert(defence_sets("egress_only").egressFilter == true, 'egress_only check failed');
assert(defence_sets("msgauth_only").msgAuth == true, 'msgauth_only check failed');
assert(defence_sets("ratelimit_only").rateLimit == true, 'ratelimit_only check failed');
fprintf('Check 4: Each single preset targets its intended defence      : OK\n');

% Check 5: Default call with 0 arguments returns "none" (all false)
defDefault = defence_sets();
valsDefault = cellfun(@(f) defDefault.(f), cellstr(expectedFields));
assert(isequal(defDefault, defNone), 'Check 5 Failed: Default call must return "none".');
fprintf('Check 5: Default 0-argument call defence_sets() returns "none": OK\n');

% Check 6: All presets produce identical struct field signatures
for k = 1:nPresets
    d = defence_sets(allPresets(k));
    fNames = string(fieldnames(d));
    assert(isequal(sort(fNames), sort(expectedFields(:))), ...
        'Check 6 Failed: Inconsistent field names for preset %s.', allPresets(k));
end
fprintf('Check 6: Uniform struct fields across all %d presets          : OK\n', nPresets);

% Check 7: Case-insensitivity and alias support
assert(isequal(defence_sets("MFA_ONLY"), defence_sets("mfa_only")), 'Case-insensitive test failed');
assert(isequal(defence_sets("undefended"), defence_sets("none")), 'Alias "undefended" test failed');
assert(isequal(defence_sets("defended"), defence_sets("all")), 'Alias "defended" test failed');
fprintf('Check 7: Case-insensitivity and preset aliases                : OK\n');

% Check 8: Clean error thrown on unknown preset
errorCaught = false;
try
    defence_sets("invalid_preset_xyz");
catch ME
    if strcmp(ME.identifier, 'defence_sets:UnknownPreset')
        errorCaught = true;
    end
end
assert(errorCaught, 'Check 8 Failed: Expected defence_sets:UnknownPreset error was not thrown.');
fprintf('Check 8: Unknown preset cleanly triggers expected error       : OK\n');

fprintf('\nAll checks passed. Module 10 is working correctly.\n');

%% 6. Visualization Figure: Defence Presets & Countermeasures
fig = figure('Name', 'Module 10: D3FEND Defence Presets Matrix', ...
             'NumberTitle', 'off', 'Color', 'w');

% Subplot 1: Horizontal Bar Chart of Active Controls per Preset
subplot(1, 2, 1);
yIdx = 1:nPresets;
b1 = barh(yIdx, activeCounts);
b1.FaceColor = [0.00, 0.45, 0.74]; % Solid blue
grid on;
set(gca, 'YTick', yIdx, 'YTickLabel', cellstr(allPresets), 'FontSize', 9);
xlim([0, 8.5]);
xlabel('Number of Active Defences (out of 7)', 'FontWeight', 'bold');
ylabel('Preset Scenario', 'FontWeight', 'bold');
title('Active D3FEND Controls per Scenario Preset', 'FontSize', 11, 'FontWeight', 'bold');

% Add numeric value labels next to bars
for k = 1:nPresets
    text(activeCounts(k) + 0.25, yIdx(k), sprintf('%d', activeCounts(k)), ...
        'VerticalAlignment', 'middle', 'FontWeight', 'bold', 'FontSize', 9);
end

% Subplot 2: D3FEND Countermeasures by NIST CSF Function
subplot(1, 2, 2);
xIdx = 1:nFields;

% Construct 7x4 matrix mapping each switch to its NIST CSF 2.0 Function:
% Columns: 1 = Protect, 2 = Detect, 3 = Detect / Respond, 4 = Respond / Recover
% Values are set to 2 (the total scenarios activating each switch: 1 single + 1 all)
nistMatrix = zeros(nFields, 4);
nistMatrix(1, 1) = 2; % userTraining: Protect
nistMatrix(2, 1) = 2; % mfa:          Protect
nistMatrix(3, 1) = 2; % segmentation: Protect
nistMatrix(4, 2) = 2; % honeytokens:  Detect
nistMatrix(5, 3) = 2; % egressFilter: Detect / Respond
nistMatrix(6, 1) = 2; % msgAuth:      Protect
nistMatrix(7, 4) = 2; % rateLimit:    Respond / Recover

b2 = bar(xIdx, nistMatrix, 'stacked');
b2(1).FaceColor = [0.13, 0.59, 0.45]; % Protect (Teal Green)
b2(2).FaceColor = [0.85, 0.33, 0.10]; % Detect (Amber Orange)
b2(3).FaceColor = [0.49, 0.18, 0.56]; % Detect / Respond (Purple)
b2(4).FaceColor = [0.93, 0.69, 0.13]; % Respond / Recover (Gold Yellow)

grid on;
set(gca, 'XTick', xIdx, 'XTickLabel', cellstr(expectedFields), ...
         'XTickLabelRotation', 30, 'FontSize', 9);
ylim([0, 3.4]);
ylabel('Scenarios Activating Control', 'FontWeight', 'bold');
xlabel('D3FEND Countermeasure Switch', 'FontWeight', 'bold');
title('D3FEND Countermeasures by NIST CSF Function', 'FontSize', 11, 'FontWeight', 'bold');
legend({'Protect', 'Detect', 'Detect / Respond', 'Respond / Recover'}, ...
       'Location', 'northoutside', 'Orientation', 'horizontal', 'FontSize', 8);

% Add numeric value labels on top of bars
for k = 1:nFields
    text(xIdx(k), 2.15, '2', ...
        'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 9);
end

fprintf('Figure opened: "Module 10: D3FEND Defence Presets Matrix"\n');

%% ---- Save Figure to "figures" Folder ----
if ~exist('figures', 'dir')
    mkdir('figures');
end
drawnow;
exportgraphics(fig, fullfile('figures', 'verify_defence_sets.png'), 'Resolution', 300);

