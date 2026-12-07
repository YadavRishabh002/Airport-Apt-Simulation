%% RUN_ALL_CHECKS: Master Validation Runner for All Modules
% Runs every verify_*.m script in module order. Each script's command-window
% output is captured silently (so clc inside scripts cannot blank your screen).
% Figures are closed after each script saves them to figures/.
% Prints one PASS/FAIL line per script, then a final summary.
%
% Usage:
%   run_all_checks          % Modules 2-10 unit & component checks (~30 s)
%   run_all_checks(true)    % Modules 2-12: all checks + run_experiment + make_plots (~75 s)

function run_all_checks(includeExperiment)

if nargin < 1
    includeExperiment = false;
end

scriptNames = { ...
    'verify_network',          'Module  2: Network Builder';        ...
    'verify_passengers',       'Module  3: Passenger Generator';    ...
    'verify_campaign',         'Module  4: Campaign Definition';    ...
    'verify_identity_store',   'Module  5: Identity Store Model';   ...
    'verify_attack_path',      'Module  6: Attack Path Helper';     ...
    'verify_attempt_step',     'Module  7: Single-Step Attempt';    ...
    'verify_defence_sets',     'Module 10: Defence Sets';           ...
    'verify_campaign_runner',  'Module  8: Campaign Runner';        ...
    'verify_gate_qos',         'Module  9: Gate QoS Model';         ...
};

if includeExperiment
    scriptNames(end+1, :) = {'verify_experiment', 'Module 11: Master Experiment Runner'};
    scriptNames(end+1, :) = {'make_plots',        'Module 12: Report Figures Generator'};
end

nScripts  = size(scriptNames, 1);
passed    = false(nScripts, 1);
elapsed   = zeros(nScripts, 1);
errMsgs   = cell(nScripts, 1);
captured  = cell(nScripts, 1);

fprintf('########################################################################\n');
fprintf('#              RUN_ALL_CHECKS — %d scripts                             #\n', nScripts);
fprintf('########################################################################\n\n');

% Keep figures hidden in background during batch run so MATLAB Online doesn't
% lag or flash 10 figure tabs across the screen. Figures still save to figures/.
set(groot, 'defaultFigureVisible', 'off');
cleanupObj = onCleanup(@() set(groot, 'defaultFigureVisible', 'on'));

for k = 1:nScripts
    sName  = scriptNames{k, 1};
    sLabel = scriptNames{k, 2};

    fprintf('  [%d/%d] %-35s  running...', k, nScripts, sLabel);

    tStart = tic;
    try
        % evalc captures ALL output (fprintf, disp, clc) into a string
        % so the command window stays clean and the user sees progress.
        captured{k} = evalc(['evalin(''base'', ''' sName ''');']);
        close all;

        passed(k)  = true;
        elapsed(k) = toc(tStart);
        errMsgs{k} = '';
        fprintf('\b\b\b\b\b\b\b\b\b\b  PASS (%.1fs)\n', elapsed(k));

    catch ME
        close all;
        passed(k)  = false;
        elapsed(k) = toc(tStart);
        errMsgs{k} = ME.message;
        captured{k} = '';
        fprintf('\b\b\b\b\b\b\b\b\b\b  FAIL (%.1fs)\n', elapsed(k));
    end
end

%% Summary
fprintf('\n########################################################################\n');
fprintf('#                       SUMMARY                                        #\n');
fprintf('########################################################################\n\n');

for k = 1:nScripts
    if passed(k)
        tag = 'PASS';
    else
        tag = 'FAIL';
    end
    fprintf('  %-35s  %s  (%5.1fs)\n', scriptNames{k, 2}, tag, elapsed(k));
end

nPass = sum(passed);
nFail = nScripts - nPass;
fprintf('\n  Result: %d / %d PASSED  |  Total: %.1f s\n', nPass, nScripts, sum(elapsed));

if nFail > 0
    fprintf('\n  ---- FAILURE DETAILS ----\n');
    for k = 1:nScripts
        if ~passed(k)
            fprintf('\n  %s:\n    %s\n', scriptNames{k, 2}, errMsgs{k});
        end
    end
end

fprintf('\n  Figures saved:\n');
if exist('figures', 'dir')
    figFiles = dir(fullfile('figures', '*.png'));
    for f = 1:numel(figFiles)
        fprintf('    figures/%s\n', figFiles(f).name);
    end
end
if exist('report_figures', 'dir')
    repFiles = dir(fullfile('report_figures', '*.png'));
    if ~isempty(repFiles)
        fprintf('  Report figures saved:\n');
        for f = 1:numel(repFiles)
            fprintf('    report_figures/%s\n', repFiles(f).name);
        end
    end
end

fprintf('\n########################################################################\n');
fprintf('  To see full output of any script, run it individually:\n');
fprintf('    >> verify_network\n');
fprintf('    >> verify_campaign_runner\n');
fprintf('    etc.\n');
fprintf('########################################################################\n\n');

end
