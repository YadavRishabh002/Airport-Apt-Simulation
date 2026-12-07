%PRINT_REPORT_NUMBERS  Print every number the report quotes, from the saved results.
%
%   Run this AFTER the step-by-step run (verify_* scripts, make_plots,
%   run_sensitivity, run_scaling, run_robustness, run_stopstep, run_realdata).
%   It does NOT move, delete or re-run any of those results. It only:
%     - reads results/experiment_results.mat, sensitivity.mat, scaling.mat,
%       robustness.mat, stopstep.csv and realdata.csv and prints the numbers;
%     - runs two extra checks:
%         F. 1,000 vs 10,000 trials vs the closed-form formula of Section 4.9
%         G. segmentation with firewall detection 0.50, 0.25 and 0
%   Output: results/report_numbers_<date_time>.txt (a new file every run,
%   nothing is overwritten). Time: about 1-2 minutes.
%   Added 28 Nov 2026. Only reads the verified model; changes no model file.

if ~exist('config_params.m', 'file')
    error('Run this from the PRJ-Cyber folder (config_params.m not found).');
end
rnNeed = fullfile('results', {'experiment_results.mat','sensitivity.mat','scaling.mat', ...
                              'robustness.mat','stopstep.csv','realdata.csv'});
for rnI = 1:numel(rnNeed)
    if ~exist(rnNeed{rnI}, 'file')
        error('Missing %s. Run the step-by-step scripts first.', rnNeed{rnI});
    end
end
diary off;
rnLog = fullfile('results', ['report_numbers_' char(datetime('now', 'Format', 'yyyyMMdd_HHmmss')) '.txt']);
diary(rnLog);
fprintf('PRINT_REPORT_NUMBERS started %s\n', char(datetime('now')));

%% 2. Every number the report uses
rnP   = config_params();
rnG   = build_airport_network(rnP);
rnPAX = generate_passengers(rnP);
rnS   = load(fullfile('results', 'experiment_results.mat'));
rnE   = rnS.expResults;
rnNames = rnE.presets;

fprintf('\n\n#################### REPORT NUMBERS ####################\n');

fprintf('\n--- A. Master table (report Table 5.1) ---\n');
disp(rnE.tables.master(:, {'Preset','SysA_Success_Pct','SysA_Success_CI95','SysA_Detect_Pct', ...
    'SysA_RecsOnBreach','SysB_RecsOnBreach','Rec_Reduction_Pct','Item_Reduction_Pct', ...
    'SysA_FakePasses','SysB_FakePasses','SysA_ExpectedRecs','SysB_ExpectedRecs'}));
fprintf('\n--- B. Single-control ranking (Table 5.2) ---\n');
disp(rnE.tables.ranking(:, {'D3FEND_Defence','SuccessRate_Pct','DetectionRate_Pct','SysA_ExpectedRecs','SysA_MarginalReducPct','SysB_MarginalReducPct'}));
fprintf('\n--- C. Gate QoS (Section 5.5) ---\n');
disp(rnE.tables.qos);

fprintf('\n--- D. Time to breach and time to detect, System A (Sections 4.5, 5.3, 5.11) ---\n');
fprintf('%-20s %10s %12s %12s %12s %12s\n', 'Preset', 'GaveUp%', 'AllTrials_h', 'Breach_mean', 'Breach_med', 'Detect_mean');
for rnI = 1:numel(rnNames)
    rnR = rnE.campaign.sysA{rnI};
    rnTb = rnR.totalHours(rnR.success);  rnTd = rnR.totalHours(rnR.detected);
    if isempty(rnTb), rnTb = NaN; end
    if isempty(rnTd), rnTd = NaN; end
    fprintf('%-20s %10.1f %12.1f %12.1f %12.1f %12.1f\n', rnNames(rnI), 100*rnR.giveUpRate, ...
        mean(rnR.totalHours), mean(rnTb), median(rnTb), mean(rnTd));
end
rnR0 = rnE.campaign.sysA{1};
rnBreachHour = mean(rnP.campaignStartWindow) + mean(rnR0.totalHours(rnR0.success));
fprintf('Undefended mean breach hour = %.1f h (day %.1f of the simulation clock)\n', rnBreachHour, rnBreachHour/24);

fprintf('\n--- E. Identity store sizes (Sections 4.4, 4.9, 5.3) ---\n');
fprintf('Biometric passengers generated          : %d (%.2f%%)\n', sum(rnPAX.UseBiometric), 100*mean(rnPAX.UseBiometric));
fprintf('System A store at end (hour %d)         : %d\n', rnP.nDays*24, records_in_store(rnPAX, rnP, 'A', rnP.nDays*24));
fprintf('Store at hour 132: A %d, B %d\n', records_in_store(rnPAX, rnP, 'A', 132), records_in_store(rnPAX, rnP, 'B', 132));
fprintf('Store at mean breach hour %.1f: A %d, B %d\n', rnBreachHour, ...
    records_in_store(rnPAX, rnP, 'A', rnBreachHour), records_in_store(rnPAX, rnP, 'B', rnBreachHour));

fprintf('\n--- F. Simulation (1,000 and 10,000 trials) against the closed-form formula ---\n');
[~, ~, rnHtU] = attack_path(rnG, rnP, false);
[~, ~, rnHtS] = attack_path(rnG, rnP, true);
rnP10 = rnP; rnP10.nTrials = 10000;
fprintf('%-20s %9s %9s %9s | %9s %9s %9s\n', 'Preset', 'Succ1k', 'Succ10k', 'Formula', 'Det1k', 'Det10k', 'Formula');
for rnPr = ["none","training_only","mfa_only","segmentation_only","honeytokens_only","egress_only","all"]
    [rnFs, rnFd] = rn_chain(rn_steps(rnP, rnHtU, rnHtS, rnPr), 1 + rnP.maxRetries);
    rnR1 = rnE.campaign.sysA{find(rnNames == rnPr, 1)};
    rnR10 = run_campaign("System A", rnPr, rnP10, rnPAX, rnG);
    fprintf('%-20s %8.2f%% %8.2f%% %8.2f%% | %8.1f%% %8.1f%% %8.1f%%\n', rnPr, ...
        100*rnR1.successRate, 100*rnR10.successRate, 100*rnFs, ...
        100*rnR1.detectionRate, 100*rnR10.detectionRate, 100*rnFd);
end

fprintf('\n--- G. Firewall detection probability (not in the +/-50%% test) ---\n');
rnNone = run_campaign("System A", "none", rnP, rnPAX, rnG);
rnExpNone = rnNone.successRate * rnNone.meanRecordsOnSuccess;
for rnFw = [0.50 0.25 0]
    rnPf = rnP; rnPf.def.fwHopDetect = rnFw;
    rnSeg = run_campaign("System A", "segmentation_only", rnPf, rnPAX, rnG);
    fprintf('fwHopDetect = %.2f : segmentation success %.1f%%, cut in expected records %.1f%%\n', ...
        rnFw, 100*rnSeg.successRate, 100*(1 - rnSeg.successRate*rnSeg.meanRecordsOnSuccess/rnExpNone));
end

fprintf('\n--- H. Purge window and rate-limit break point (Section 5.7) ---\n');
rnSe = load(fullfile('results', 'sensitivity.mat'));
disp(table(rnSe.sensResults.purge.hours(:), round(rnSe.sensResults.purge.sysB_expRecs(:)), ...
    round(100*(1 - rnSe.sensResults.purge.sysB_expRecs(:)/rnSe.sensResults.purge.sysA_expRecs(1)), 1), ...
    'VariableNames', {'PurgeHours','ExpectedRecsB','LowerThanA_pct'}));
rnQ = rnSe.sensResults.qos;
for rnK = [18 19 20 30]
    fprintf('%d sources: %.1f%% diverted\n', rnK, rnQ.manualDivertPct(rnQ.sources == rnK));
end

fprintf('\n--- I. Scaling (Table 5.4) ---\n');
rnSc = load(fullfile('results', 'scaling.mat'));
disp(table(rnSc.scales(:), rnSc.sc_nodes(:), rnSc.sc_edges(:), rnSc.sc_hopsFlat(:), rnSc.sc_hopsSeg(:), ...
    100*rnSc.sc_successNone(:), 100*rnSc.sc_successSeg(:), rnSc.sc_runtime(:), ...
    'VariableNames', {'Scale','Nodes','Links','HopsFlat','HopsSeg','SuccNone','SuccSeg','Runtime_s'}));

fprintf('\n--- J. Robustness (Finding 10) ---\n');
rnRb = load(fullfile('results', 'robustness.mat'));
fprintf('Segmentation cut: min %.1f%%, max %.1f%%, baseline %.1f%%\n', ...
    min([rnRb.seg_pct_lo; rnRb.seg_pct_hi]), max([rnRb.seg_pct_lo; rnRb.seg_pct_hi]), rnRb.baselinePctRed);
fprintf('Best control in the 18 cases: %s\n', strjoin(unique(string(rnRb.bestControl(:)))', ', '));

fprintf('\n--- K. Stop-step table (Table 5.6) ---\n');
disp(readtable(fullfile('results', 'stopstep.csv')));

fprintf('\n--- L. Published-input check (Tables 5.7, 5.8) ---\n');
rnRD = readtable(fullfile('results', 'realdata.csv'));
disp(rnRD);
rnRDn = rnRD(strcmp(rnRD.Scenario, 'RealData') & strcmp(rnRD.Preset, 'none'), :);
fprintf('Published inputs: System B holds %.1f%% fewer records per breach than System A\n', ...
    100*(1 - rnRDn.RecordsB/rnRDn.RecordsA));

fprintf('\n#################### END OF REPORT NUMBERS ####################\n');
fprintf('Finished %s. Log saved to %s\n', char(datetime('now')), rnLog);
diary off;

%% ---------- local helper functions ----------
function [pS, pD] = rn_chain(steps, M)
% Closed-form chain (report Section 4.9): success and detection probability.
pS = 1; pD = 0;
for i = 1:size(steps, 1)
    ps = steps(i, 1); pd = steps(i, 2);
    q = (1 - pd) * (1 - ps);
    S = (1 - q^M) / (1 - q);
    pD = pD + pS * pd * S;
    pS = pS * (1 - pd) * ps * S;
end
end

function steps = rn_steps(P, htU, htS, presetName)
% Per-attempt [success, detection] of every step for one preset (as in run_campaign).
d = defence_sets(presetName);
p1 = P.step1.p; d1 = P.step1.detect;
if d.userTraining, p1 = p1 * P.def.trainingPFactor; d1 = d1 + P.def.trainingDetectUp; end
p2 = P.step2.p;
if d.mfa, p2 = P.def.mfaP; end
if d.segmentation, ht = htS; else, ht = htU; end
d5 = P.step5.detect;
if d.honeytokens, d5 = P.def.honeyDetect; end
p6 = P.step6.p; d6 = P.step6.detect;
if d.egressFilter, p6 = p6 * P.def.egressPFactor; d6 = P.def.egressDetect; end
steps = [p1 d1; p2 P.step2.detect; P.step3.p P.step3.detect; ...
         ht.SuccessProb ht.DetectProb; P.step5.p d5; p6 d6];
end
