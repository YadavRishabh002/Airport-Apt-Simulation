%% VERIFY_IDENTITY_STORE
% Verification script for Module 5: Identity-Store Model (records_in_store.m)
%
% Tests:
%   1. Monotonic growth of System A (no purge: records never decrease)
%   2. Strict purge compliance of System B (credentials expire 24h after flight)
%   3. Contrast at Day 6 attack window (System A blast radius >> System B)
%   4. Item counts match sensitive field definitions (A: 4 fields, B: 2 fields)
%   5. Scalar activeMask matches row index counts
%   6. Vectorized time calculation matches scalar calls
%
% Visualisation:
%   Plots 2-panel comparative curves over 21 days:
%   - Panel 1: Active Passenger Records in IDSRV (System A vs System B)
%   - Panel 2: Total Sensitive Data Items Exposed

clear; clc; close all;

fprintf('=================================================================\n');
fprintf('  VERIFY_IDENTITY_STORE: Module 5 Test Runner\n');
fprintf('=================================================================\n\n');

%% 1. Load Parameters & Generate Passengers
fprintf('Loading configuration and generating synthetic passengers...\n');
P = config_params();
PAX = generate_passengers(P);

totalPax = height(PAX);
totalBio = sum(PAX.UseBiometric);
fprintf('Total Passengers: %d | Total Biometric Users: %d\n\n', totalPax, totalBio);

%% 2. Point Evaluation at Day 6 Attack Window
tAttack = mean(P.campaignStartWindow); % 132 hours
fprintf('--- Evaluation at Day 6 Attack Window (t = %.1f hours) ---\n', tAttack);

[recA_atk, itemA_atk, maskA_atk] = records_in_store(PAX, P, 'System A', tAttack);
[recB_atk, itemB_atk, maskB_atk] = records_in_store(PAX, P, 'System B', tAttack);

fprintf('System A (Centralised) : %6d records exposed | %7d data items exposed\n', recA_atk, itemA_atk);
fprintf('System B (SSI / Purge) : %6d records exposed | %7d data items exposed\n', recB_atk, itemB_atk);
fprintf('Reduction via System B : %6.1f%% fewer records | %6.1f%% fewer data items\n\n', ...
    (1 - recB_atk / recA_atk) * 100, (1 - itemB_atk / itemA_atk) * 100);

%% 3. Run Assertion Checks
fprintf('--- Running Assertion Checks ---\n');

% Check 1: Monotonicity of System A
sampleHours = linspace(10, 480, 20);
recA_sample = records_in_store(PAX, P, 'System A', sampleHours);
assert(all(diff(recA_sample) >= 0), ...
    'Check 1 Failed: System A records must monotonically increase over time.');
fprintf('Check 1: System A monotonic retention (no purge)  : OK\n');

% Check 2: System B purge constraint after all flights depart + purge window
maxDepHour = max(PAX.DepartHour);
tAfterAllPurged = maxDepHour + P.purgeHoursB + 5;
[recB_after, itemB_after] = records_in_store(PAX, P, 'System B', tAfterAllPurged);
assert(recB_after == 0 && itemB_after == 0, ...
    'Check 2 Failed: System B must have 0 records after all flights and purge window.');
fprintf('Check 2: System B full purge after schedule       : OK (0 records at t = %.1fh)\n', tAfterAllPurged);

% Check 3: At Day 6 attack, System A holds substantially more records than System B
assert(recA_atk > 3 * recB_atk, ...
    'Check 3 Failed: System A should hold far more records than System B on Day 6.');
fprintf('Check 3: Day 6 blast radius contrast (A >> B)     : OK (Ratio: %.2fx)\n', recA_atk / recB_atk);

% Check 4: Sensitive fields item count ratio
numFieldsA = numel(P.sensitiveFieldsA);
numFieldsB = numel(P.sensitiveFieldsB);
assert(itemA_atk == recA_atk * numFieldsA, 'Check 4 Failed: Item count for System A incorrect.');
assert(itemB_atk == recB_atk * numFieldsB, 'Check 4 Failed: Item count for System B incorrect.');
fprintf('Check 4: Data item math verified (A: 4, B: 2)     : OK\n');

% Check 5: Active mask consistency
assert(sum(maskA_atk) == recA_atk, 'Check 5 Failed: maskA sum mismatch.');
assert(sum(maskB_atk) == recB_atk, 'Check 5 Failed: maskB sum mismatch.');
fprintf('Check 5: Logical mask indexing consistency        : OK\n');

% Check 6: Vectorized time evaluation consistency
tTest = [50, 100, 150, 200];
recA_vec = records_in_store(PAX, P, 'System A', tTest);
recB_vec = records_in_store(PAX, P, 'System B', tTest);
for i = 1:numel(tTest)
    [rA, ~] = records_in_store(PAX, P, 'System A', tTest(i));
    [rB, ~] = records_in_store(PAX, P, 'System B', tTest(i));
    assert(rA == recA_vec(i) && rB == recB_vec(i), ...
        'Check 6 Failed: Vectorized time results do not match scalar calls.');
end
fprintf('Check 6: Vectorized evaluation consistency        : OK\n');

fprintf('\nAll checks passed. Module 5 is working correctly.\n');

%% 4. Visualisation
timelineHours = 0:2:max(PAX.DepartHour) + 36;
[recordsA, itemsA] = records_in_store(PAX, P, 'System A', timelineHours);
[recordsB, itemsB] = records_in_store(PAX, P, 'System B', timelineHours);

fig = figure('Name', 'Module 5: Identity Store Exposure Dynamics', ...
             'Color', 'w', 'Position', [120, 120, 1000, 500]);

% Subplot 1: Passenger Records in Store
subplot(1, 2, 1);
hold on;
% Shade attack window
patch([P.campaignStartWindow(1), P.campaignStartWindow(2), ...
       P.campaignStartWindow(2), P.campaignStartWindow(1)], ...
      [0, 0, max(recordsA)*1.05, max(recordsA)*1.05], ...
      [1, 0.9, 0.9], 'EdgeColor', 'none', 'DisplayName', 'Day 6 Attack Window');

plot(timelineHours, recordsA, 'r-', 'LineWidth', 2.2, 'DisplayName', 'System A (Centralised - No Purge)');
plot(timelineHours, recordsB, 'b-', 'LineWidth', 2.2, 'DisplayName', 'System B (SSI / 24h Purge)');
hold off;
grid on;
xlabel('Simulation Time (Hours)', 'FontWeight', 'bold');
ylabel('Active Passenger Records in IDSRV', 'FontWeight', 'bold');
title('Records Held in Identity Store over 21 Days', 'FontSize', 11);
legend('Location', 'northwest');
ylim([0, max(recordsA) * 1.05]);

% Subplot 2: Total Sensitive Items Exposed
subplot(1, 2, 2);
hold on;
patch([P.campaignStartWindow(1), P.campaignStartWindow(2), ...
       P.campaignStartWindow(2), P.campaignStartWindow(1)], ...
      [0, 0, max(itemsA)*1.05, max(itemsA)*1.05], ...
      [1, 0.9, 0.9], 'EdgeColor', 'none', 'DisplayName', 'Day 6 Attack Window');

plot(timelineHours, itemsA, 'r--', 'LineWidth', 2.2, 'DisplayName', 'System A (4 fields/record)');
plot(timelineHours, itemsB, 'b--', 'LineWidth', 2.2, 'DisplayName', 'System B (2 fields/record)');
hold off;
grid on;
xlabel('Simulation Time (Hours)', 'FontWeight', 'bold');
ylabel('Sensitive Data Items Exposed', 'FontWeight', 'bold');
title('Total Data Items at Risk over 21 Days', 'FontSize', 11);
legend('Location', 'northwest');
ylim([0, max(itemsA) * 1.05]);

fprintf('Figure opened: "Module 5: Identity Store Exposure Dynamics"\n');

%% ---- Save Figure to "figures" Folder ----
if ~exist('figures', 'dir')
    mkdir('figures');
end
drawnow;
exportgraphics(fig, fullfile('figures', 'verify_identity_store.png'), 'Resolution', 300);
