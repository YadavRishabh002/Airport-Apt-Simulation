%RUN_REALDATA  Re-run the APT campaign with real published figures in place
%   of the assumed ones in config_params.m (real-data check).
%
%   Changes made to a copy of P (config_params.m itself is NOT edited):
%     step1.p             0.60  -> 0.331   KnowBe4 2025: baseline phish-prone 33.1%
%     def.trainingPFactor 0.50  -> 0.598   KnowBe4 2025: 19.8% after 90 days (19.8/33.1)
%     def.mfaP            0.10  -> 0.0115  Microsoft 2023: MFA cuts risk 98.56% with leaked
%                                          credentials (0.80 x (1 - 0.9856))
%     all detection p     x k            k chosen so the undefended campaign is detected
%                                          43% of the time (Mandiant M-Trends 2025)
%     all step hours      x s            s chosen so a successful attack takes a median of
%                                          11 days (Mandiant M-Trends 2025 dwell time)
%     paxPerDay           5000 -> 24500   so biometric passengers = 17,150/day
%                                          (Delhi DigiYatra use, Jan-Nov 2025: 57.28 lakh)
%   Not changed (no public measurement found): fwHopP, honeyDetect,
%   egressPFactor and the gate parameters.
%
%   Output: printed table and results/realdata.csv
%   Run time: a few minutes (larger passenger table).

fprintf('\n=== run_realdata.m  (real-data check) ===\n');
if ~exist('results','dir'); mkdir('results'); end

P0 = config_params();
presets = {'none','training_only','mfa_only','segmentation_only', ...
           'honeytokens_only','egress_only','all'};

%% ---------- Scenario 1: our assumptions (unchanged) ----------
PAX0 = generate_passengers(P0);
G    = build_airport_network(P0);

%% ---------- Scenario 2: real-data calibrated ----------
PR = P0;
PR.step1.p             = 0.331;
PR.def.trainingPFactor = 0.198/0.331;
PR.def.mfaP            = 0.80*(1-0.9856);
PR.paxPerDay           = round(17150/P0.bioShare);
PR.nDays               = 40;   % fixed 27 Nov 2026: with 11-day campaigns about 1 in 5 breaches
                                % fell after the last flight of a 21-day schedule, where System B's
                                % store had already emptied. 40 days keeps every breach inside the schedule.

% (a) detection scale k: bisection so undefended detection = 43%
lo = 0.5; hi = 4;
for it = 1:20
    k = (lo+hi)/2;
    rng(P0.seed);
    r = run_campaign('System A','none', scaleDetect(PR,k), PAX0, G);
    if r.detectionRate < 0.43; lo = k; else; hi = k; end
end
k = (lo+hi)/2;
PR = scaleDetect(PR,k);
fprintf('Detection scale k = %.3f\n', k);

% (b) time scale s: median duration of a successful attack = 11 days
rng(P0.seed);
r = run_campaign('System A','none', PR, PAX0, G);
s = (11*24) / median(r.totalHours(r.success));
PR = scaleHours(PR,s);
fprintf('Time scale s = %.2f (median attack before: %.1f h)\n', s, median(r.totalHours(r.success)));

PAXR = generate_passengers(PR);

%% ---------- Run both scenarios ----------
scen = {'Assumed', P0, PAX0; 'RealData', PR, PAXR};
T = table();
for sI = 1:2
    Pc = scen{sI,2}; PAXc = scen{sI,3};
    baseA = NaN;
    for pr = 1:numel(presets)
        rng(P0.seed); rA = run_campaign('System A', presets{pr}, Pc, PAXc, G);
        rng(P0.seed); rB = run_campaign('System B', presets{pr}, Pc, PAXc, G);
        eA = rA.successRate*rA.meanRecordsOnSuccess;
        eB = rB.successRate*rB.meanRecordsOnSuccess;
        if pr == 1; baseA = eA; end
        T = [T; table(string(scen{sI,1}), string(presets{pr}), ...
             100*rA.successRate, 100*rA.detectionRate, ...
             rA.meanRecordsOnSuccess, rB.meanRecordsOnSuccess, eA, eB, ...
             100*(1-eA/baseA), ...
             'VariableNames',{'Scenario','Preset','SuccessPct','DetectedPct', ...
             'RecordsA','RecordsB','ExpectedA','ExpectedB','CutVsNonePct'})]; %#ok<AGROW>
    end
end

disp(T);
writetable(T, fullfile('results','realdata.csv'));
fprintf('Saved results/realdata.csv\n');

%% ---------- helpers ----------
function P = scaleDetect(P,k)
    f = {'step1','step2','step3','hop','step5','step6'};
    for i = 1:numel(f); P.(f{i}).detect = min(1, P.(f{i}).detect*k); end
    P.def.trainingDetectUp = min(1, P.def.trainingDetectUp*k);
    P.def.fwHopDetect      = min(1, P.def.fwHopDetect*k);
    P.def.honeyDetect      = min(1, P.def.honeyDetect*k);
    P.def.egressDetect     = min(1, P.def.egressDetect*k);
end
function P = scaleHours(P,s)
    f = {'step1','step2','step3','hop','step5','step6'};
    for i = 1:numel(f); P.(f{i}).hours = P.(f{i}).hours*s; end
end
