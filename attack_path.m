function [pathNodes, pathLatency, hopTable, G_active, edgePath] = attack_path(G, arg2, arg3)
%ATTACK_PATH  Computes the lowest-latency lateral movement route on the airport network.
%
%   [pathNodes, pathLatency, hopTable, G_active, edgePath] = attack_path(G, defSwitches)
%   [pathNodes, pathLatency, hopTable, G_active, edgePath] = attack_path(G, P, defSwitches)
%
%   Inputs:
%       G           - Airport network graph from build_airport_network()
%                     (If omitted or empty, build_airport_network() is called)
%       defSwitches - Defence controls configuration (can be passed as 2nd or 3rd argument):
%                     - Struct containing logical field .segmentation or .networkIsolation
%                     - OR boolean scalar (true = segmentation ON, false = OFF)
%                     - (If omitted or empty, defaults to false / undefended)
%       P           - (Optional) Configuration struct from config_params()
%                     (If omitted or empty, config_params() is called)
%
%   Outputs:
%       pathNodes   - String array of node names along the shortest path
%       pathLatency - Total cumulative latency along the path in milliseconds
%       hopTable    - Table detailing each hop, its latency, firewall traversal,
%                     and corresponding per-hop success and detection probabilities
%       G_active    - The graph used for routing (flat edges removed if segmented)
%       edgePath    - Vector of edge indices in G_active forming the path
%
%   Network Segmentation Model (MITRE D3FEND: Network Isolation):
%       - Undefended (segmentation OFF):
%           SW_ADMIN connects directly to CORE_A/B (flat shortcuts).
%           Shortest path: STAFF1 -> SW_ADMIN -> CORE_A -> SW_DC -> IDSRV (2.3 ms).
%       - Defended (segmentation ON):
%           Flat SW_ADMIN <-> CORE_A/B edges are removed. Traffic must route
%           through SW_ADMIN -> INT_FW -> CORE_A/B.
%           Shortest path: STAFF1 -> SW_ADMIN -> INT_FW -> CORE_A -> SW_DC -> IDSRV (7.3 ms).
%           Traverses INT_FW, enforcing P.def.fwHopP (0.05) and P.def.fwHopDetect (0.50).

%% 1. Flexible Argument Parsing
if nargin < 1 || isempty(G)
    G = build_airport_network();
end

if nargin == 1
    P = config_params();
    defSwitches = false;
elseif nargin == 2
    % Check if 2nd argument is config struct P or defence switches
    if isstruct(arg2) && isfield(arg2, 'foothold')
        P = arg2;
        defSwitches = false;
    else
        P = config_params();
        defSwitches = arg2;
    end
else
    P = arg2;
    defSwitches = arg3;
    if isempty(P)
        P = config_params();
    end
end

% Parse segmentation flag from defSwitches
if isempty(defSwitches)
    isSegmented = false;
elseif isstruct(defSwitches)
    if isfield(defSwitches, 'segmentation')
        isSegmented = logical(defSwitches.segmentation);
    elseif isfield(defSwitches, 'networkIsolation')
        isSegmented = logical(defSwitches.networkIsolation);
    elseif isfield(defSwitches, 'NetworkIsolation')
        isSegmented = logical(defSwitches.NetworkIsolation);
    else
        isSegmented = false;
    end
else
    isSegmented = logical(defSwitches);
end

G_active = G;

%% 2. Apply Network Segmentation Defence
if isSegmented
    % Remove flat shortcuts from Admin switch to Core switches
    flatEdges = [ ...
        "SW_ADMIN", "CORE_A"; ...
        "SW_ADMIN", "CORE_B" ...
    ];
    for k = 1:size(flatEdges, 1)
        eIdx = findedge(G_active, flatEdges(k, 1), flatEdges(k, 2));
        if eIdx > 0
            G_active = rmedge(G_active, flatEdges(k, 1), flatEdges(k, 2));
        end
    end
end

%% 3. Compute Shortest Path (Lowest Latency Route)
foothold = char(P.foothold);
target   = char(P.targetServer);

[rawPath, pathLatency, edgePath] = shortestpath(G_active, foothold, target);

if isempty(rawPath)
    error('attack_path:NoPath', ...
        'No route exists between %s and %s in the active network.', foothold, target);
end

pathNodes = string(rawPath);

%% 4. Assemble Hop Table
nHops = numel(pathNodes) - 1;
fromNodes = strings(nHops, 1);
toNodes   = strings(nHops, 1);
hopLatency = zeros(nHops, 1);
isFwHop    = false(nHops, 1);
hopSuccess = zeros(nHops, 1);
hopDetect  = zeros(nHops, 1);
hopHours   = repmat(P.hop.hours, nHops, 1);

for h = 1:nHops
    u = pathNodes(h);
    v = pathNodes(h + 1);
    fromNodes(h) = u;
    toNodes(h)   = v;
    
    eIdx = findedge(G_active, u, v);
    if eIdx > 0
        hopLatency(h) = G_active.Edges.Weight(eIdx);
    else
        hopLatency(h) = NaN;
    end
    
    % Firewall penalty applied only when entering the firewall node (SW_ADMIN -> INT_FW)
    % The attacker crosses the internal firewall once; egress from firewall to Core uses normal hop values.
    if v == "INT_FW"
        isFwHop(h)    = true;
        hopSuccess(h) = P.def.fwHopP;       % 0.05 under segmentation
        hopDetect(h)  = P.def.fwHopDetect;  % 0.50 under segmentation
    else
        isFwHop(h)    = false;
        hopSuccess(h) = P.hop.p;            % 0.85 baseline
        hopDetect(h)  = P.hop.detect;       % 0.03 baseline
    end
end

hopNum = (1:nHops)';

hopTable = table( ...
    hopNum, ...
    fromNodes, ...
    toNodes, ...
    hopLatency, ...
    isFwHop, ...
    hopSuccess, ...
    hopDetect, ...
    hopHours, ...
    'VariableNames', { ...
        'HopNum', ...
        'FromNode', ...
        'ToNode', ...
        'Latency_ms', ...
        'IsFirewallHop', ...
        'SuccessProb', ...
        'DetectProb', ...
        'MeanHours' ...
    } ...
);

end
