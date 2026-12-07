function results = run_campaign(sysName, defPreset, P, PAX, G)
% RUN_CAMPAIGN  Monte Carlo simulator for multi-stage MITRE ATT&CK APT campaign.
%
% Syntax:
%   results = run_campaign(sysName, defPreset)
%   results = run_campaign(sysName, defPreset, P)
%   results = run_campaign(sysName, defPreset, P, PAX, G)
%
% Part of the MITRE ATT&CK - D3FEND Cyber Defence Simulation Framework.
% Spec reference: Section 5, item 8; Section 6; Section 7; Section 8.
%
% Inputs:
%   sysName    - "System A" / "A" (Centralised) or "System B" / "B" (SSI / Decentralised)
%   defPreset  - Preset name (string/char, e.g. "none", "all", "mfa_only")
%                OR a struct of defence switches from defence_sets().
%                Defaults to "none" if omitted.
%   P          - (Optional) Configuration struct from config_params().
%   PAX        - (Optional) Passenger table from generate_passengers(P).
%   G          - (Optional) Airport network graph from build_airport_network().
%
% Outputs:
%   results    - Struct containing per-trial arrays and aggregated metrics:
%       .success          - (nTrials x 1 logical) True if full main chain (Steps 1..6) succeeded
%       .stopStep         - (nTrials x 1 double) Step number where campaign ended (1..6)
%       .detected         - (nTrials x 1 logical) True if attacker was detected at any point
%       .gaveUp           - (nTrials x 1 logical) True if attacker gave up without detection
%       .totalHours       - (nTrials x 1 double) Total elapsed campaign duration in hours
%       .recordsExposed   - (nTrials x 1 double) Passenger records compromised (0 if not exfiltrated)
%       .itemsExposed     - (nTrials x 1 double) Sensitive data items compromised (0 if not exfiltrated)
%       .fakeGatePasses   - (nTrials x 1 double) Fake gate messages accepted (0..P.injectAttempts)
%       .latMoveSuccess   - (nTrials x 1 logical) True if Step 4 (lateral movement) completed
%
%       Summary Metrics:
%       .successRate      - Fraction of trials reaching successful exfiltration
%       .detectionRate    - Fraction of trials where attacker was caught
%       .giveUpRate       - Fraction of trials where attacker gave up without detection
%       .meanHours        - Average campaign duration across all trials
%       .meanRecords      - Average records exposed across all trials
%       .meanItems        - Average items exposed across all trials
%       .meanFakePasses   - Average fake gate passes accepted across all trials
%       .meanRecordsOnSuccess - Average records exposed on successful trials only
%       .meanItemsOnSuccess   - Average items exposed on successful trials only
%
%       Metadata:
%       .sysName          - Normalized architecture name ("System A" or "System B")
%       .defPreset        - Preset name used
%       .defSwitches      - Struct of 7 defence switches used
%       .nTrials          - Total Monte Carlo repetitions simulated

%% 1. Default Arguments and Setup
if nargin < 1 || isempty(sysName)
    sysName = "System A";
end
if nargin < 2 || isempty(defPreset)
    defPreset = "none";
end
if nargin < 3 || isempty(P)
    P = config_params();
end
if nargin < 4 || isempty(PAX)
    PAX = generate_passengers(P);
end
if nargin < 5 || isempty(G)
    G = build_airport_network();
end

% Normalize system identity
sysStr = upper(strtrim(string(sysName)));
if contains(sysStr, "B")
    canonicalSys = "System B";
    isSysA = false;
else
    canonicalSys = "System A";
    isSysA = true;
end

% Resolve defence switches struct
if ischar(defPreset) || isstring(defPreset)
    presetName = string(defPreset);
    defSwitches = defence_sets(presetName);
elseif isstruct(defPreset)
    defSwitches = defPreset;
    presetName = "custom";
else
    defSwitches = defence_sets("none");
    presetName = "none";
end

% Set seed for reproducible Monte Carlo trials
rng(P.seed);

%% 2. Lateral Movement Route & Hop Table
% attack_path evaluates segmentation switch internally:
% - Undefended: 4 hops (STAFF1 -> SW_ADMIN -> CORE_A -> SW_DC -> IDSRV)
% - Segmented:  5 hops forced through INT_FW
[~, ~, hopTable] = attack_path(G, P, defSwitches);
nHops = height(hopTable);

%% 3. Preallocate Output Arrays
nTrials = P.nTrials;
resSuccess        = false(nTrials, 1);
resStopStep       = zeros(nTrials, 1);
resDetected       = false(nTrials, 1);
resGaveUp         = false(nTrials, 1);
resTotalHours     = zeros(nTrials, 1);
resRecordsExposed = zeros(nTrials, 1);
resItemsExposed   = zeros(nTrials, 1);
resFakeGatePasses = zeros(nTrials, 1);
resLatMoveSuccess = false(nTrials, 1);

%% 4. Monte Carlo Simulation Loop
for t = 1:nTrials
    % Randomized campaign start time within Day 6 window [120, 144]
    campStart = P.campaignStartWindow(1) + rand() * (P.campaignStartWindow(2) - P.campaignStartWindow(1));
    totalHours = 0;
    campDetected = false;
    stopStep = 0;

    % -------------------------------------------------------------
    % STEP 1: Initial Access (T1566.001 - Spearphishing Attachment)
    % -------------------------------------------------------------
    pS1 = P.step1.p;
    pD1 = P.step1.detect;
    mH1 = P.step1.hours;
    if defSwitches.userTraining
        pS1 = pS1 * P.def.trainingPFactor;
        pD1 = pD1 + P.def.trainingDetectUp;
    end
    [s1, d1, h1] = attempt_step(pS1, pD1, mH1, P.maxRetries);
    totalHours = totalHours + h1;
    if d1
        campDetected = true;
        stopStep = 1;
    elseif ~s1
        stopStep = 1;
    end

    % -------------------------------------------------------------
    % STEP 2: Persistence / Valid Accounts (T1078)
    % -------------------------------------------------------------
    if stopStep == 0
        pS2 = P.step2.p;
        pD2 = P.step2.detect;
        mH2 = P.step2.hours;
        if defSwitches.mfa
            pS2 = P.def.mfaP;
        end
        [s2, d2, h2] = attempt_step(pS2, pD2, mH2, P.maxRetries);
        totalHours = totalHours + h2;
        if d2
            campDetected = true;
            stopStep = 2;
        elseif ~s2
            stopStep = 2;
        end
    end

    % -------------------------------------------------------------
    % STEP 3: Discovery / Network Service Discovery (T1046)
    % -------------------------------------------------------------
    if stopStep == 0
        pS3 = P.step3.p;
        pD3 = P.step3.detect;
        mH3 = P.step3.hours;
        [s3, d3, h3] = attempt_step(pS3, pD3, mH3, P.maxRetries);
        totalHours = totalHours + h3;
        if d3
            campDetected = true;
            stopStep = 3;
        elseif ~s3
            stopStep = 3;
        end
    end

    % -------------------------------------------------------------
    % STEP 4: Lateral Movement (T1021 - Remote Services)
    % Walks the hop table hop-by-hop on the airport network graph
    % -------------------------------------------------------------
    latMoveOk = false;
    if stopStep == 0
        latMoveOk = true;
        for hopIdx = 1:nHops
            pHopS = hopTable.SuccessProb(hopIdx);
            pHopD = hopTable.DetectProb(hopIdx);
            mHHop = hopTable.MeanHours(hopIdx);
            [sH, dH, hH] = attempt_step(pHopS, pHopD, mHHop, P.maxRetries);
            totalHours = totalHours + hH;
            if dH
                campDetected = true;
                latMoveOk = false;
                stopStep = 4;
                break;
            elseif ~sH
                latMoveOk = false;
                stopStep = 4;
                break;
            end
        end
    end
    resLatMoveSuccess(t) = latMoveOk;

    % -------------------------------------------------------------
    % SIDE BRANCH: Gate Message Manipulation (T1565.002)
    % Rule: Runs ONLY if lateral movement completed!
    % -------------------------------------------------------------
    fakePasses = 0;
    if latMoveOk
        if isSysA
            if defSwitches.msgAuth
                pGateAccept = P.forgeProbB;
            else
                pGateAccept = P.acceptProbA;
            end
        else
            % System B: cryptographic credential verification always enforced
            pGateAccept = P.forgeProbB;
        end
        % Attacker injects P.injectAttempts fake "MATCH_SUCCESS" messages
        fakePasses = sum(rand(P.injectAttempts, 1) < pGateAccept);
    end
    resFakeGatePasses(t) = fakePasses;

    % -------------------------------------------------------------
    % STEP 5: Collection (T1213 - Data from Repositories)
    % -------------------------------------------------------------
    if stopStep == 0
        pS5 = P.step5.p;
        pD5 = P.step5.detect;
        mH5 = P.step5.hours;
        if defSwitches.honeytokens
            pD5 = P.def.honeyDetect;
        end
        [s5, d5, h5] = attempt_step(pS5, pD5, mH5, P.maxRetries);
        totalHours = totalHours + h5;
        if d5
            campDetected = true;
            stopStep = 5;
        elseif ~s5
            stopStep = 5;
        end
    end

    % -------------------------------------------------------------
    % STEP 6: Exfiltration Over C2 Channel (T1041)
    % -------------------------------------------------------------
    if stopStep == 0
        pS6 = P.step6.p;
        pD6 = P.step6.detect;
        mH6 = P.step6.hours;
        if defSwitches.egressFilter
            pS6 = pS6 * P.def.egressPFactor;
            pD6 = P.def.egressDetect;
        end
        [s6, d6, h6] = attempt_step(pS6, pD6, mH6, P.maxRetries);
        totalHours = totalHours + h6;
        if d6
            campDetected = true;
            stopStep = 6;
        elseif ~s6
            stopStep = 6;
        end
    end

    % -------------------------------------------------------------
    % Compile Trial Results and Identity Store Breach
    % -------------------------------------------------------------
    if stopStep == 0
        % Exfiltration succeeded!
        resSuccess(t)  = true;
        resStopStep(t) = 6;
        breachTime = campStart + totalHours;
        [nRec, nItem] = records_in_store(PAX, P, canonicalSys, breachTime);
        resRecordsExposed(t) = nRec;
        resItemsExposed(t)   = nItem;
    else
        resSuccess(t)        = false;
        resStopStep(t)       = stopStep;
        resRecordsExposed(t) = 0;
        resItemsExposed(t)   = 0;
    end

    resDetected(t)   = campDetected;
    resGaveUp(t)     = (~resSuccess(t)) && (~campDetected);
    resTotalHours(t) = totalHours;
end

%% 5. Package Output Struct
results.success          = resSuccess;
results.stopStep         = resStopStep;
results.detected         = resDetected;
results.gaveUp           = resGaveUp;
results.totalHours       = resTotalHours;
results.recordsExposed   = resRecordsExposed;
results.itemsExposed     = resItemsExposed;
results.fakeGatePasses   = resFakeGatePasses;
results.latMoveSuccess   = resLatMoveSuccess;

% Aggregated Statistics
results.successRate      = mean(resSuccess);
results.detectionRate    = mean(resDetected);
results.giveUpRate       = mean(resGaveUp);
results.meanHours        = mean(resTotalHours);
results.meanRecords      = mean(resRecordsExposed);
results.meanItems        = mean(resItemsExposed);
results.meanFakePasses   = mean(resFakeGatePasses);

if any(resSuccess)
    results.meanRecordsOnSuccess = mean(resRecordsExposed(resSuccess));
    results.meanItemsOnSuccess   = mean(resItemsExposed(resSuccess));
else
    results.meanRecordsOnSuccess = 0;
    results.meanItemsOnSuccess   = 0;
end

% Metadata
results.sysName          = canonicalSys;
results.defPreset        = presetName;
results.defSwitches      = defSwitches;
results.nTrials          = nTrials;

end
