function qosResults = gate_qos(scenarioName, P, paxArrivals)
% GATE_QOS  Time-stepped queuing simulation of e-gate biometric verification at IDSRV.
%
% Syntax:
%   qosResults = gate_qos()                       % runs "attack" scenario by default
%   qosResults = gate_qos(scenarioName)           % "normal", "attack", or "defended"
%   qosResults = gate_qos(scenarioName, P)        % custom config struct
%   qosResults = gate_qos(scenarioName, P, paxArrivals) % synchronized passenger arrivals
%
% Part of the MITRE ATT&CK - D3FEND Cyber Defence Simulation Framework.
% Spec reference: Section 5, item 9; Section 6 (T1499); Section 7 (Rate Limiting).
%
% Inputs:
%   scenarioName - "normal"   (no attack, baseline 30-min peak load)
%                  "attack"   (T1499 DoS flood active, rate-limiting OFF)
%                  "defended" (T1499 DoS flood active, rate-limiting ON - capped per source)
%                  (Case-insensitive, defaults to "attack")
%   P            - (Optional) Configuration struct from config_params().
%   paxArrivals  - (Optional) Vector of legitimate passenger arrivals per second (1800x1).
%                  If omitted, generated via base MATLAB Poisson process with seed P.seed.
%
% Outputs:
%   qosResults   - Struct containing per-second time series and summary metrics:
%       .time            - (1800x1 double) Simulation second (1..P.qos.duration)
%       .paxArrivals     - (1800x1 double) Passenger arrivals at e-gates per second
%       .egatePaxRate    - (1800x1 double) Rolling 60-s e-gate throughput (passengers/min)
%       .latency         - (1800x1 double) Queue waiting time at IDSRV (seconds)
%       .queueLength     - (1800x1 double) Queued verification requests at IDSRV
%       .droppedRequests - (1800x1 double) Requests dropped due to buffer overflow
%       .manualPax       - (1800x1 double) Passengers diverted to manual lane (wait > timeout)
%       .egatePax        - (1800x1 double) Passengers successfully processed at e-gates
%
%       Summary Totals:
%       .scenario        - Canonical scenario name ("normal", "attack", or "defended")
%       .totalPax        - Total passenger arrivals over duration
%       .totalEgatePax   - Total passengers successfully verified at e-gates
%       .totalManualPax  - Total passengers diverted to manual lane
%       .manualDivertPct - Percentage of passengers sent to manual lane
%       .totalDropped    - Total dropped verification requests
%       .maxLatency      - Peak queue wait time (seconds)
%       .meanAttackLatency - Average latency during attack window (s 600..1200)
%       .maxQueue        - Peak queue depth (requests)
%
% Finding:
%   QoS is identical for System A and System B because both depend on IDSRV
%   for real-time passenger verification. SSI minimizes data exposure, but
%   availability resilience against DoS requires network traffic controls (Rate Limiting).

%% 1. Default Arguments and Setup
if nargin < 1 || isempty(scenarioName)
    scenarioName = "attack";
end
if nargin < 2 || isempty(P)
    P = config_params();
end

scenKey = lower(strtrim(string(scenarioName)));
if contains(scenKey, "norm") || contains(scenKey, "base")
    canonicalScenario = "normal";
elseif contains(scenKey, "def") || contains(scenKey, "rate")
    canonicalScenario = "defended";
else
    canonicalScenario = "attack";
end

T = P.qos.duration; % 1800 seconds (30 minutes)

%% 2. Legitimate Passenger Arrival Generation (Base MATLAB Poisson)
% Generates Poisson random arrivals without Statistics Toolbox (Knuth algorithm)
if nargin < 3 || isempty(paxArrivals)
    rng(P.seed);
    lam = P.qos.paxRate; % 1.0 passenger / second
    L = exp(-lam);
    pax = zeros(T, 1);
    p = ones(T, 1);
    active = true(T, 1);
    while any(active)
        pax(active) = pax(active) + 1;
        p(active) = p(active) .* rand(sum(active), 1);
        active = active & (p > L);
    end
    paxArrivals = pax - 1;
else
    paxArrivals = paxArrivals(:);
    if numel(paxArrivals) ~= T
        error('gate_qos:InvalidInput', 'paxArrivals must have length P.qos.duration (%d).', T);
    end
end

%% 3. Preallocate Time-Series Arrays
timeVec          = (1:T)';
queueLength      = zeros(T, 1);
latency          = zeros(T, 1);
droppedRequests  = zeros(T, 1);
manualPax        = zeros(T, 1);
egatePax         = zeros(T, 1);

%% 4. Time-Stepped Queue Simulation (1-Second Steps)
currentQueue = 0.0;
serverCap    = P.qos.serverRate;      % 40 requests/s
bufferCap    = P.qos.buffer;          % 400 requests
timeoutSec   = P.qos.timeout;         % 8 seconds
reqPerPax    = P.qos.reqPerPax;       % 3 requests per passenger

atkStart     = P.qos.attackStart;     % Second 600
atkEnd       = P.qos.attackEnd;       % Second 1200
rawAtkRate   = P.qos.attackRate;      % 600 requests/s
nSources     = P.qos.attackSources;   % 12 compromised devices
sourceCap    = P.qos.perSourceCap;    % 2 req/s per source

for t = 1:T
    % A. Legitimate request arrivals from passengers arriving this second
    rLegit = paxArrivals(t) * reqPerPax;

    % B. Attack request arrivals
    if t >= atkStart && t < atkEnd
        switch canonicalScenario
            case "normal"
                rAttack = 0.0;
            case "attack"
                rAttack = rawAtkRate; % 600 req/s flood (unmitigated)
            case "defended"
                % Inbound traffic filtering caps each compromised source at 2 req/s
                rAttack = nSources * sourceCap; % 24 req/s flood (mitigated)
        end
    else
        rAttack = 0.0;
    end

    rTotalIn = rLegit + rAttack;

    % C. Buffer admission check (excess beyond bufferCap is dropped)
    availBuffer = bufferCap - currentQueue;
    if rTotalIn <= availBuffer
        rAccepted = rTotalIn;
        rDropped  = 0.0;
    else
        rAccepted = max(0.0, availBuffer);
        rDropped  = rTotalIn - rAccepted;
    end
    droppedRequests(t) = rDropped;

    % D. Service queue processing
    qBeforeService = currentQueue + rAccepted;
    rServed = min(serverCap, qBeforeService);
    currentQueue = qBeforeService - rServed;
    queueLength(t) = currentQueue;

    % E. Latency (queue wait delay in seconds)
    curLat = currentQueue / serverCap;
    latency(t) = curLat;

    % F. Passenger outcome: if wait exceeds timeout, passenger goes to manual lane
    if curLat > timeoutSec
        manualPax(t) = paxArrivals(t);
        egatePax(t)  = 0.0;
    else
        manualPax(t) = 0.0;
        egatePax(t)  = paxArrivals(t);
    end
end

%% 5. Rolling E-Gate Throughput (Passengers / Minute)
% 60-second moving sum reflects instantaneous passengers per minute
egatePaxRate = movsum(egatePax, [59, 0]);

%% 6. Compile Results Struct
qosResults.time            = timeVec;
qosResults.paxArrivals     = paxArrivals;
qosResults.egatePaxRate    = egatePaxRate;
qosResults.latency         = latency;
qosResults.queueLength     = queueLength;
qosResults.droppedRequests = droppedRequests;
qosResults.manualPax       = manualPax;
qosResults.egatePax        = egatePax;

% Summary Metrics
qosResults.scenario        = canonicalScenario;
qosResults.totalPax        = sum(paxArrivals);
qosResults.totalEgatePax   = sum(egatePax);
qosResults.totalManualPax  = sum(manualPax);
qosResults.manualDivertPct = (sum(manualPax) / sum(paxArrivals)) * 100;
qosResults.totalDropped    = sum(droppedRequests);
qosResults.maxLatency      = max(latency);
qosResults.maxQueue        = max(queueLength);

atkIdx = (timeVec >= atkStart & timeVec < atkEnd);
if any(atkIdx)
    qosResults.meanAttackLatency = mean(latency(atkIdx));
else
    qosResults.meanAttackLatency = 0.0;
end

end
