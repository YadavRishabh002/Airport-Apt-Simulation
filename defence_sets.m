function [def, allPresets] = defence_sets(presetName)
% DEFENCE_SETS  Returns configuration struct of D3FEND defensive control switches.
%
%   def = defence_sets()
%   def = defence_sets(presetName)
%   [def, allPresets] = defence_sets(...)
%
% Part of the MITRE ATT&CK - D3FEND Cyber Defence Simulation Framework.
% Spec reference: Section 5, item 10; Section 7.
%
% Inputs:
%   presetName  - (Optional) String or char array specifying the defence preset.
%                 Case-insensitive. Defaults to "none" if omitted or empty.
%
% Outputs:
%   def         - 1x1 struct containing 7 logical switches (all false by default):
%
%       .userTraining  - Counters: ATT&CK Step 1 / T1566.001 (Initial Access / Phishing)
%                        D3FEND:   User Training / Email Analysis
%                        NIST CSF: Protect (PR.AT)
%                        Effect:   Halves phishing success rate and increases detection
%                        Param:    P.def.trainingPFactor, P.def.trainingDetectUp
%
%       .mfa           - Counters: ATT&CK Step 2 / T1078 (Persistence / Valid Accounts)
%                        D3FEND:   Multi-factor Authentication
%                        NIST CSF: Protect (PR.AC)
%                        Effect:   Stolen password alone rarely succeeds
%                        Param:    P.def.mfaP
%
%       .segmentation  - Counters: ATT&CK Step 4 / T1021 (Lateral Movement / Remote Services)
%                        D3FEND:   Network Isolation
%                        NIST CSF: Protect (PR.AC, PR.IR)
%                        Effect:   Removes flat Admin->Core shortcuts; forces route
%                                  through INT_FW with heavy detection and delay
%                        Param:    P.def.fwHopP, P.def.fwHopDetect
%
%       .honeytokens   - Counters: ATT&CK Step 5 / T1213 (Collection / Data Repositories)
%                        D3FEND:   Decoy Object (Honeytokens)
%                        NIST CSF: Detect (DE.CM)
%                        Effect:   Touches decoy records in store, triggering alarm
%                        Param:    P.def.honeyDetect
%
%       .egressFilter  - Counters: ATT&CK Step 6 / T1041 (Exfiltration Over C2 Channel)
%                        D3FEND:   Outbound Traffic Filtering
%                        NIST CSF: Detect / Respond (DE.AE, RS.MI)
%                        Effect:   Blocks unauthorized outbound data transfers
%                        Param:    P.def.egressPFactor, P.def.egressDetect
%
%       .msgAuth       - Counters: ATT&CK Side Branch 1 / T1565.002 (Transmitted Data Manipulation)
%                        D3FEND:   Message Authentication (Signed Credentials)
%                        NIST CSF: Protect (PR.DS)
%                        Effect:   E-gates enforce cryptographic signature verification
%                        Param:    P.forgeProbB (0.02) vs P.acceptProbA (0.90)
%
%       .rateLimit     - Counters: ATT&CK Side Branch 2 / T1499 (Endpoint Denial of Service)
%                        D3FEND:   Inbound Traffic Filtering (Rate Limiting)
%                        NIST CSF: Respond / Recover (RS.MI, RC.RP)
%                        Effect:   Enforces per-source request caps during gate flood
%                        Param:    P.qos.perSourceCap
%
%   allPresets  - String array of all canonical preset names:
%                 ["none", "training_only", "mfa_only", "segmentation_only", ...
%                  "honeytokens_only", "egress_only", "msgauth_only", ...
%                  "ratelimit_only", "all"]
%
% Design Rule:
%   In strict adherence to the project specification, NO numeric parameters
%   or probabilities are defined in this file. All quantitative parameters
%   reside solely in config_params.m.

%% 1. Canonical Preset Names
allPresets = [ ...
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

%% 2. Default Argument Handling
if nargin < 1 || isempty(presetName)
    presetName = "none";
end

presetKey = lower(strtrim(string(presetName)));

%% 3. Base Switch Struct (All False by Default)
% Counters T1566.001 | D3FEND: User Training / Email Analysis | NIST: Protect | Uses P.def.trainingPFactor, P.def.trainingDetectUp
def.userTraining  = false;

% Counters T1078 | D3FEND: Multi-factor Authentication | NIST: Protect | Uses P.def.mfaP
def.mfa           = false;

% Counters T1021 | D3FEND: Network Isolation | NIST: Protect | Uses P.def.fwHopP, P.def.fwHopDetect
def.segmentation  = false;

% Counters T1213 | D3FEND: Decoy Object (Honeytokens) | NIST: Detect | Uses P.def.honeyDetect
def.honeytokens   = false;

% Counters T1041 | D3FEND: Outbound Traffic Filtering | NIST: Detect / Respond | Uses P.def.egressPFactor, P.def.egressDetect
def.egressFilter  = false;

% Counters T1565.002 | D3FEND: Message Authentication (Signed Credentials) | NIST: Protect | Uses P.forgeProbB vs P.acceptProbA
def.msgAuth       = false;

% Counters T1499 | D3FEND: Inbound Traffic Filtering (Rate Limiting) | NIST: Respond / Recover | Uses P.qos.perSourceCap
def.rateLimit     = false;

%% 4. Apply Preset
switch presetKey
    case {"none", "undefended", "baseline", "off"}
        % All switches remain false

    case {"all", "defended", "full", "on"}
        def.userTraining  = true;
        def.mfa           = true;
        def.segmentation  = true;
        def.honeytokens   = true;
        def.egressFilter  = true;
        def.msgAuth       = true;
        def.rateLimit     = true;

    case {"training_only", "usertraining_only", "training"}
        def.userTraining  = true;

    case {"mfa_only", "mfa"}
        def.mfa           = true;

    case {"segmentation_only", "segmentation", "isolation_only"}
        def.segmentation  = true;

    case {"honeytokens_only", "honeytoken_only", "honeytokens", "honeytoken", "decoy_only"}
        def.honeytokens   = true;

    case {"egress_only", "egressfilter_only", "egress_filtering_only", "egressfilter", "egress"}
        def.egressFilter  = true;

    case {"msgauth_only", "messageauth_only", "msg_auth_only", "signed_credentials_only", "msgauth"}
        def.msgAuth       = true;

    case {"ratelimit_only", "ratelimiting_only", "rate_limit_only", "ratelimit"}
        def.rateLimit     = true;

    otherwise
        error("defence_sets:UnknownPreset", ...
            "Unknown defence preset '%s'. Valid presets are:\n  %s", ...
            presetName, strjoin(allPresets, ", "));
end

end
