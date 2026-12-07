%% VERIFY_ATTEMPT_STEP
% Verification script for Module 7: Single-Step Attempt Helper (attempt_step.m)
%
% Methodology:
%   Runs 50,000 Monte Carlo trials with fixed parameters and compares the
%   observed empirical rates with closed-form analytical formulas:
%     q = (1 - pDetect) * (1 - pSuccess)
%     M = 1 + maxRetries
%     P(Success)  = (1 - pDetect) * pSuccess * (1 - q^M) / (1 - q)
%     P(Detected) = pDetect * (1 - q^M) / (1 - q)
%     P(GiveUp)   = q^M
%     E[Hours]    = meanHours * (1 - q^M) / (1 - q)
%
% Tests:
%   1. Observed Success rate matches formula (|err| < 0.01)
%   2. Observed Detection rate matches formula (|err| < 0.01)
%   3. Observed Give-Up rate matches formula (|err| < 0.01)
%   4. Observed Mean Hours matches theoretical expectation
%   5. Complete probability partition (Success + Detected + GiveUp = 1)
%   6. Edge case: Certain success (pSuccess=1, pDetect=0)
%   7. Edge case: Certain detection (pSuccess=0, pDetect=1)
%   8. Edge case: Zero-chance failure (pSuccess=0, pDetect=0)
%
% Visualisation:
%   Plots observed vs theoretical comparison bar chart and duration distribution.

clear; clc; close all;

fprintf('=================================================================\n');
fprintf('  VERIFY_ATTEMPT_STEP: Module 7 Test Runner\n');
fprintf('=================================================================\n\n');

%% 1. Fixed Benchmark Parameters
P = config_params();
rng(P.seed); % Reproducible RNG

pSuccess   = 0.60;   % e.g. Step 1 Phishing baseline
pDetect    = 0.05;   % 5% detection per attempt
meanHours  = 12.0;   % 12 hours mean duration
maxRetries = 3;      % Up to 3 retries (M = 4 max attempts)

fprintf('Benchmark Parameters:\n');
fprintf('  pSuccess   = %.2f\n', pSuccess);
fprintf('  pDetect    = %.2f\n', pDetect);
fprintf('  meanHours  = %.1f hours\n', meanHours);
fprintf('  maxRetries = %d (Max attempts: %d)\n\n', maxRetries, 1 + maxRetries);

%% 2. Closed-Form Analytical Formulas
q = (1.0 - pDetect) * (1.0 - pSuccess); % Clean failure probability per attempt
M = 1 + maxRetries;
geomSum = (1.0 - q^M) / (1.0 - q);

expSuccess      = (1.0 - pDetect) * pSuccess * geomSum;
expDetected     = pDetect * geomSum;
expGiveUp       = q^M;
expMeanAttempts = geomSum;
expMeanHours    = meanHours * geomSum;

%% 3. Monte Carlo Simulation (50,000 trials)
nTrials = 50000;
fprintf('Running %d Monte Carlo trials...\n', nTrials);

resSuccess  = false(nTrials, 1);
resDetected = false(nTrials, 1);
resHours    = zeros(nTrials, 1);
resAttempts = zeros(nTrials, 1);

tic;
for i = 1:nTrials
    [resSuccess(i), resDetected(i), resHours(i), resAttempts(i)] = ...
        attempt_step(pSuccess, pDetect, meanHours, maxRetries);
end
elapsed = toc;
fprintf('Simulation completed in %.2f seconds (%.0f trials/sec).\n\n', ...
    elapsed, nTrials / elapsed);

%% 4. Statistical Aggregation
obsSuccess      = mean(resSuccess);
obsDetected     = mean(resDetected);
obsGiveUp       = mean(~resSuccess & ~resDetected);
obsMeanAttempts = mean(resAttempts);
obsMeanHours    = mean(resHours);

%% 5. Display Formatted Comparison Table
fprintf('--- Observed vs Theoretical Expected Rates (%d trials) ---\n', nTrials);
fprintf('Metric               Observed       Expected       Abs Error\n');
fprintf('------------------------------------------------------------\n');
fprintf('P(Success)           %7.4f        %7.4f        %7.4f\n', ...
    obsSuccess, expSuccess, abs(obsSuccess - expSuccess));
fprintf('P(Detected)          %7.4f        %7.4f        %7.4f\n', ...
    obsDetected, expDetected, abs(obsDetected - expDetected));
fprintf('P(Give-Up)           %7.4f        %7.4f        %7.4f\n', ...
    obsGiveUp, expGiveUp, abs(obsGiveUp - expGiveUp));
fprintf('Mean Attempts        %7.3f        %7.3f        %7.3f\n', ...
    obsMeanAttempts, expMeanAttempts, abs(obsMeanAttempts - expMeanAttempts));
fprintf('Mean Duration (h)    %7.2f        %7.2f        %7.2f\n', ...
    obsMeanHours, expMeanHours, abs(obsMeanHours - expMeanHours));
fprintf('------------------------------------------------------------\n\n');

%% 6. Run Assertion Checks
fprintf('--- Running Assertion Checks ---\n');

% Check 1: Success rate match
errSuccess = abs(obsSuccess - expSuccess);
assert(errSuccess < 0.01, 'Check 1 Failed: Success error %.4f exceeds 0.01 tolerance.', errSuccess);
fprintf('Check 1: Success rate matches theoretical formula  : OK (err: %.4f)\n', errSuccess);

% Check 2: Detection rate match
errDetect = abs(obsDetected - expDetected);
assert(errDetect < 0.01, 'Check 2 Failed: Detect error %.4f exceeds 0.01 tolerance.', errDetect);
fprintf('Check 2: Detection rate matches theoretical formula: OK (err: %.4f)\n', errDetect);

% Check 3: Give-up rate match
errGiveUp = abs(obsGiveUp - expGiveUp);
assert(errGiveUp < 0.01, 'Check 3 Failed: Give-up error %.4f exceeds 0.01 tolerance.', errGiveUp);
fprintf('Check 3: Give-up rate matches theoretical formula  : OK (err: %.4f)\n', errGiveUp);

% Check 4: Duration expectation match
errHours = abs(obsMeanHours - expMeanHours) / expMeanHours;
assert(errHours < 0.03, 'Check 4 Failed: Duration error %.2f%% exceeds 3%% tolerance.', errHours * 100);
fprintf('Check 4: Mean duration matches expectation (%.1fh): OK (err: %.2f%%)\n', ...
    expMeanHours, errHours * 100);

% Check 5: Partition of outcomes (Success + Detected + GiveUp == 1)
assert(abs(obsSuccess + obsDetected + obsGiveUp - 1.0) < 1e-10, ...
    'Check 5 Failed: Probabilities do not sum to 1.0.');
fprintf('Check 5: Mutually exclusive outcome partition      : OK\n');

% Check 6: Edge case - Certain success (pSuccess=1, pDetect=0)
[s6, d6, h6, a6] = attempt_step(1.0, 0.0, 5.0, 3);
assert(s6 == true && d6 == false && a6 == 1, 'Check 6 Failed: Certain success failed.');
fprintf('Check 6: Edge case: Certain success (1 attempt)    : OK\n');

% Check 7: Edge case - Certain detection (pSuccess=0, pDetect=1)
[s7, d7, h7, a7] = attempt_step(0.0, 1.0, 5.0, 3);
assert(s7 == false && d7 == true && a7 == 1, 'Check 7 Failed: Certain detection failed.');
fprintf('Check 7: Edge case: Certain detection (1 attempt)  : OK\n');

% Check 8: Edge case - Complete failure (pSuccess=0, pDetect=0)
[s8, d8, h8, a8] = attempt_step(0.0, 0.0, 5.0, 3);
assert(s8 == false && d8 == false && a8 == 4, 'Check 8 Failed: Full retries give-up failed.');
fprintf('Check 8: Edge case: Full retries give up (4 att.)  : OK\n');

fprintf('\nAll checks passed. Module 7 is working correctly.\n');

%% 7. Visualisation
fig = figure('Name', 'Module 7: Single-Step Attempt Verification', ...
             'Color', 'w', 'Position', [120, 120, 1000, 480]);

% Subplot 1: Observed vs Theoretical Rates
subplot(1, 2, 1);
categories = categorical({'Success', 'Detected', 'Give-Up'});
categories = reordercats(categories, {'Success', 'Detected', 'Give-Up'});
barData = [obsSuccess, expSuccess; obsDetected, expDetected; obsGiveUp, expGiveUp];
b = bar(categories, barData, 'grouped');
b(1).FaceColor = [0.00, 0.45, 0.74]; % Blue: Observed Monte Carlo
b(2).FaceColor = [0.85, 0.33, 0.10]; % Amber: Theoretical Formula
grid on;
ylabel('Probability', 'FontWeight', 'bold');
title(sprintf('Observed vs Expected Rates (%d Trials)', nTrials), 'FontSize', 11);
legend({'Observed (Monte Carlo)', 'Theoretical (Formula)'}, 'Location', 'northeast');
ylim([0, 1.05]);

% Subplot 2: Duration Distribution (Hours)
subplot(1, 2, 2);
histogram(resHours, 50, 'Normalization', 'pdf', ...
          'FaceColor', [0.47, 0.67, 0.19], 'EdgeColor', 'none', 'FaceAlpha', 0.75);
hold on;
xline(obsMeanHours, 'b--', sprintf('Obs Mean: %.1fh', obsMeanHours), ...
      'LineWidth', 2.0, 'LabelVerticalAlignment', 'bottom');
xline(expMeanHours, 'r-', sprintf('Exp Mean: %.1fh', expMeanHours), ...
      'LineWidth', 2.0, 'LabelVerticalAlignment', 'top');
hold off;
grid on;
xlabel('Total Step Duration (Hours)', 'FontWeight', 'bold');
ylabel('Probability Density', 'FontWeight', 'bold');
title('Distribution of Step Duration (Simulated)', 'FontSize', 11);

fprintf('Figure opened: "Module 7: Single-Step Attempt Verification"\n');

%% ---- Save Figure to "figures" Folder ----
if ~exist('figures', 'dir')
    mkdir('figures');
end
drawnow;
exportgraphics(fig, fullfile('figures', 'verify_attempt_step.png'), 'Resolution', 300);
