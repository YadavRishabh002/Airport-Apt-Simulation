function P = config_params()
%CONFIG_PARAMS  Every simulation assumption, in one place.
%
%   IMPORTANT: every number in this file is an ASSUMPTION chosen for the
%   simulation. None of them is a measured value from a real airport or
%   from the real DigiYatra system. Change values HERE only, never inside
%   the other files, so the report can list all assumptions from one file.

%% ---------------- Randomness ----------------
P.seed = 42;                    % same seed -> same results every run

%% ---------------- Network scaling ----------------
P.netScale = 1;                 % 1 = baseline (98 nodes, 106 edges); >1 replicates terminal/gates/admin groups

%% ---------------- Synthetic passenger data ----------------
P.nDays         = 21;           % days of flights generated
P.paxPerDay     = 5000;         % passengers per day
P.flightsPerDay = 40;           % departures per day
P.nAirlines     = 4;            % AL1..AL4
P.bioShare      = 0.70;         % share of passengers using face boarding

%% ---------------- Identity system rules ----------------
% System A = centralised biometric system
% System B = DigiYatra-like self-sovereign identity (SSI) system
P.shareLeadHours = 24;          % credential reaches airport up to 24 h before departure
P.purgeHoursB    = 24;          % System B deletes data 24 h after departure (DigiYatra's public policy)
P.sensitiveFieldsA = ["Name","GovtID","Phone","FaceTemplate"]; % central DB stores full profile
P.sensitiveFieldsB = ["Name","FaceTemplate"];                  % airport side stores only flight-day credential

%% ---------------- APT campaign (Monte Carlo) ----------------
P.nTrials     = 1000;           % simulated attack campaigns per scenario
P.maxRetries  = 3;              % APT retries a failed step up to 3 times (persistence)
P.campaignStartWindow = [24*5, 24*6];   % campaign starts on day 6 (hours)
P.foothold     = "STAFF1";      % phished staff workstation
P.targetServer = "IDSRV";       % identity / biometric server

% Step 1: Initial Access (T1566.001 - Spearphishing Attachment)
P.step1.p      = 0.60;          % probability phishing lure is opened & executes
P.step1.detect = 0.05;          % probability email gateway or user alerts SOC
P.step1.hours  = 12.0;          % mean hours for lure delivery and user interaction

% Step 2: Persistence / Access (T1078 - Valid Accounts)
P.step2.p      = 0.80;          % probability harvested credentials create persistent session
P.step2.detect = 0.05;          % probability credential misuse triggers alert
P.step2.hours  = 6.0;           % mean hours to establish persistent foothold

% Step 3: Discovery (T1046 - Network Service Discovery)
P.step3.p      = 0.90;          % probability internal port/service scan finds target servers
P.step3.detect = 0.05;          % probability reconnaissance scan is noticed
P.step3.hours  = 3.0;           % mean hours for local subnet discovery

% Step 4: Lateral Movement (T1021 - Remote Services)
% Evaluated hop by hop along the network graph
P.hop.p      = 0.85;            % success probability per hop attempt
P.hop.detect = 0.03;            % detection probability per hop attempt
P.hop.hours  = 4.0;             % mean hours per hop attempt

% Step 5: Collection (T1213 - Data from Information Repositories)
P.step5.p      = 0.90;          % probability database dump / credential extraction succeeds
P.step5.detect = 0.05;          % probability database query anomalies are logged
P.step5.hours  = 4.0;           % mean hours to locate and stage data

% Step 6: Exfiltration (T1041 - Exfiltration Over C2 Channel)
P.step6.p      = 0.85;          % probability data egress through C2 channel succeeds
P.step6.detect = 0.05;          % probability egress volume triggers perimeter alert
P.step6.hours  = 6.0;           % mean hours to transfer staged archives

% Side branch: Gate message-injection (T1565.002 - Transmitted Data Manipulation)
P.injectAttempts = 20;          % fake "MATCH_SUCCESS" messages the attacker sends
P.acceptProbA    = 0.90;        % System A gate accepts unsigned server reply
P.forgeProbB     = 0.02;        % System B: fake passes signature check (e.g. key leak)
% NOTE: The two parameters below are currently for reference only;
% run_campaign models gate message injection as an instantaneous side branch without detection.
P.stepGateInject.detect = 0.05; % detection prob per injection attempt (reference only)
P.stepGateInject.hours  = 1.0;  % mean hours to stage injection tool (reference only)

% Side branch: Gate DoS (T1499 - Endpoint Denial of Service)
P.stepGateDoS.p      = 0.95;    % probability DoS flood degrades gate verification
P.stepGateDoS.detect = 0.20;    % detection prob of flood traffic
P.stepGateDoS.hours  = 0.5;     % mean hours to launch flood

%% ---------------- D3FEND defence effects (used from Stage 4) ----------------
P.def.trainingPFactor  = 0.5;   % user training halves phishing success
P.def.trainingDetectUp = 0.15;  % ... and staff report some phishing e-mails
P.def.mfaP             = 0.10;  % MFA: stolen password alone rarely works
P.def.fwHopP           = 0.05;  % segmentation: crossing internal firewall is hard
P.def.fwHopDetect      = 0.50;  % ... and is logged / alarmed
P.def.honeyDetect      = 0.60;  % decoy records raise alarm when touched
P.def.egressPFactor    = 0.30;  % outbound filtering blocks most exfiltration
P.def.egressDetect     = 0.40;

%% ---------------- Gate QoS model (ATT&CK T1499 Endpoint DoS) ----------------
P.qos.duration     = 1800;      % seconds simulated (30 min peak window)
P.qos.paxRate      = 1.0;       % passengers per second arriving at all e-gates (60/min)
P.qos.reqPerPax    = 3;         % requests to IDSRV per passenger (fetch, match, log)
P.qos.serverRate   = 40;        % IDSRV verification capacity (requests/s)
P.qos.buffer       = 400;       % max queued requests
P.qos.timeout      = 8;         % s; slower than this -> passenger sent to manual lane
P.qos.attackStart  = 600;       % s
P.qos.attackEnd    = 1200;      % s
P.qos.attackRate   = 600;       % flood requests/s
P.qos.attackSources = 12;       % compromised devices sending the flood
P.qos.perSourceCap = 2;         % rate limit per source (requests/s), Stage 4
end
