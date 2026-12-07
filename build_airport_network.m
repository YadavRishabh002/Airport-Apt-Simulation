function G = build_airport_network(P)
%BUILD_AIRPORT_NETWORK  Build a ~100-node airport network graph for the APT simulation.
%
%   G = build_airport_network()
%   G = build_airport_network(P)
%
%   When P.netScale > 1, the Terminal, Gates and Admin groups are replicated
%   netScale times. Each replica gets its own access switches; those switches
%   connect to both CORE_A and CORE_B (same redundant-uplink pattern as scale 1).
%   The DataCentre, DMZ, Internet and Partner zones are never replicated.
%   Calling with no arguments (or P.netScale == 1) is identical to the original.
%
%   Returns a MATLAB undirected graph G with:
%     G.Nodes  – table with columns:  Name | Type | Zone
%     G.Edges  – table with columns:  EndNodes | Latency | Capacity | Weight
%
%   Zone layout (8 zones, matches spec Section 5 Module 2):
%     Internet    – attacker C2 server + external ISP router
%     DMZ         – external firewall, mail relay, web server, internal firewall
%     Core        – two redundant core switches (CORE_A, CORE_B)
%     Terminal    – 12 check-in desks (CI1-CI12), 6 bag-drop units (BD1-BD6),
%                   6 self-service kiosks (KS1-KS6)
%     Gates       – 3 security/entry checkpoints (ENTRY1-3),
%                   12 boarding e-gates (EG1-EG12)
%     Admin       – staff workstations (STAFF1-STAFF8), IT helpdesk (HELPDESK)
%                   NOTE: flat network – Admin connects DIRECTLY to Core (no
%                   internal firewall hop). Segmentation defence adds that
%                   firewall later (in module 10).
%     DataCentre  – two CUPPS servers, identity server (IDSRV), AODB,
%                   backup server, DC switch
%     Partner     – partner firewall, 4 airline backend systems (AL1-AL4)
%
%   All numbers (latency, capacity) are ASSUMPTIONS for the simulation.
%   Change them only in config_params.m once those parameters are added there.
%   For now, the edge weights are hard-coded here and annotated inline.
%
%   USAGE (run in MATLAB Online):
%       G = build_airport_network();
%       disp(G.Nodes)         % inspect node table
%       disp(G.Edges)         % inspect edge table
%
%   See also: config_params, CUPPS_Network

% =========================================================================
%% 0.  RESOLVE PARAMETERS
% =========================================================================
if nargin < 1 || isempty(P)
    P = config_params();
end
if ~isfield(P, 'netScale')
    P.netScale = 1;
end
netScale = max(1, round(P.netScale));  % must be a positive integer

% =========================================================================
%% 1.  NODE DEFINITIONS
%      Each node gets: Name (string), Type (string), Zone (string)
% =========================================================================

% ---- Internet zone (2 nodes) ----
% The attacker's command-and-control server and the ISP edge router
internet_names = ["C2_SERVER", "ISP_ROUTER"];
internet_types = ["attacker",  "router"    ];
internet_zones = ["Internet",  "Internet"  ];

% ---- DMZ zone (4 nodes) ----
% External firewall faces the Internet; mail relay and web server face the
% airport staff and passengers; internal firewall separates DMZ from Core.
dmz_names = ["EXT_FW",   "MAIL_RELAY", "WEB_SRV",  "INT_FW"  ];
dmz_types = ["firewall", "server",     "server",    "firewall"];
dmz_zones = repmat("DMZ", 1, 4);

% ---- Core zone (2 nodes) ----
% Two redundant core switches – all major zones connect here
core_names = ["CORE_A", "CORE_B"];
core_types = ["switch",  "switch"];
core_zones = repmat("Core", 1, 2);

% ---- Terminal zone (replicated netScale times) ----
% Check-in desks (CI), bag-drop units (BD), self-service kiosks (KS)
% and their access switches
nCI = 20; nBD = 10; nKS = 8;   % scaled up to reach ~100 total nodes

term_names = string(zeros(1,0));
term_types = string(zeros(1,0));
term_zones = string(zeros(1,0));
for s = 1:netScale
    sfx = "";
    if s > 1; sfx = "_T" + s; end
    ci_n = "CI"  + string(1:nCI) + sfx;
    bd_n = "BD"  + string(1:nBD) + sfx;
    ks_n = "KS"  + string(1:nKS) + sfx;
    grp_names = [ci_n, bd_n, ks_n, "SW_CI"+sfx, "SW_BD"+sfx, "SW_KS"+sfx];
    grp_types = [repmat("checkin",1,nCI), repmat("bagdrop",1,nBD), ...
                 repmat("kiosk",1,nKS), "switch","switch","switch"];
    term_names = [term_names, grp_names]; %#ok<AGROW>
    term_types = [term_types, grp_types]; %#ok<AGROW>
    term_zones = [term_zones, repmat("Terminal",1,numel(grp_names))]; %#ok<AGROW>
end

% ---- Gates zone (replicated netScale times) ----
% Entry/security checkpoints and boarding e-gates, plus a gate switch
nEntry = 5; nEG = 18;           % 5 entry + 18 e-gates + 1 switch = 24

gate_names = string(zeros(1,0));
gate_types = string(zeros(1,0));
gate_zones = string(zeros(1,0));
for s = 1:netScale
    sfx = "";
    if s > 1; sfx = "_G" + s; end
    en_n = "ENTRY" + string(1:nEntry) + sfx;
    eg_n = "EG"    + string(1:nEG)    + sfx;
    grp_names = [en_n, eg_n, "SW_GATE"+sfx];
    grp_types = [repmat("entry_checkpoint",1,nEntry), repmat("egate",1,nEG), "switch"];
    gate_names = [gate_names, grp_names]; %#ok<AGROW>
    gate_types = [gate_types, grp_types]; %#ok<AGROW>
    gate_zones = [gate_zones, repmat("Gates",1,numel(grp_names))]; %#ok<AGROW>
end

% ---- Admin zone (replicated netScale times) ----
% Staff workstations and helpdesk – STAFF1 is the phished entry point
% (defined in config_params.m as P.foothold)
nStaff = 12;

admin_names = string(zeros(1,0));
admin_types = string(zeros(1,0));
admin_zones = string(zeros(1,0));
for s = 1:netScale
    sfx = "";
    if s > 1; sfx = "_A" + s; end
    st_n = "STAFF" + string(1:nStaff) + sfx;
    grp_names = [st_n, "HELPDESK"+sfx, "SW_ADMIN"+sfx];
    grp_types = [repmat("workstation",1,nStaff), "helpdesk","switch"];
    admin_names = [admin_names, grp_names]; %#ok<AGROW>
    admin_types = [admin_types, grp_types]; %#ok<AGROW>
    admin_zones = [admin_zones, repmat("Admin",1,numel(grp_names))]; %#ok<AGROW>
end

% ---- DataCentre zone (6 nodes) ----
% Identity server (IDSRV) is the attacker's target (config_params: P.targetServer)
dc_names = ["IDSRV",  "CUPPS1", "CUPPS2", "AODB",   "BACKUP", "SW_DC" ];
dc_types = ["idserver","server", "server", "aodb",   "backup", "switch"];
dc_zones = repmat("DataCentre", 1, 6);

% ---- Partner zone (5 nodes) ----
% Airline backend systems sit behind a dedicated partner firewall
nAL = 4;   % matches config_params P.nAirlines
al_names     = "AL" + string(1:nAL);
partner_names = ["PART_FW", al_names];
partner_types = ["firewall", repmat("airline", 1, nAL)];
partner_zones = repmat("Partner", 1, numel(partner_names));

% =========================================================================
%% 2.  ASSEMBLE NODE TABLE
% =========================================================================

% Concatenate every zone's arrays into one flat list
allNames = [internet_names, dmz_names, core_names, ...
            term_names, gate_names, admin_names, dc_names, partner_names];

allTypes = [internet_types, dmz_types, core_types, ...
            term_types, gate_types, admin_types, dc_types, partner_types];

allZones = [internet_zones, dmz_zones, core_zones, ...
            term_zones, gate_zones, admin_zones, dc_zones, partner_zones];

% Build the node table (cellstr keeps MATLAB graph() happy)
NodeTable = table( ...
    cellstr(allNames'), ...
    cellstr(allTypes'), ...
    cellstr(allZones'), ...
    'VariableNames', {'Name','Type','Zone'});

fprintf('Total nodes: %d\n', height(NodeTable));

% =========================================================================
%% 3.  EDGE DEFINITIONS
%      Each row: {source, destination, latency_ms, capacity_Mbps}
%      Latency is used as the graph Weight for shortest-path routing.
%      All values are ASSUMPTIONS (not measured).
%
%      Latency guide (assumed):
%        0.1 ms  – same-rack LAN (server-to-switch)
%        0.2 ms  – campus LAN (terminal-to-switch)
%        1.0 ms  – cross-zone (Core to DC switch, etc.)
%        5.0 ms  – firewall traversal
%       15.0 ms  – partner WAN link
%       50.0 ms  – Internet link
% =========================================================================

E = {};   % each row: {src, dst, latency, capacity}

%% -- Internet zone --
% ISP router connects to the Internet; C2 server reachable from Internet
E(end+1,:) = {"C2_SERVER",  "ISP_ROUTER", 50,  100};  % WAN to attacker C2

%% -- Internet -> DMZ (ISP router to external firewall) --
E(end+1,:) = {"ISP_ROUTER", "EXT_FW",     50, 1000};  % edge link, 1 Gbps

%% -- DMZ internal links --
% External firewall to mail and web servers (facing Internet)
E(end+1,:) = {"EXT_FW",    "MAIL_RELAY",  5,  200};
E(end+1,:) = {"EXT_FW",    "WEB_SRV",     5,  200};
% Internal firewall connects DMZ to Core
E(end+1,:) = {"EXT_FW",    "INT_FW",      1,  500};
E(end+1,:) = {"INT_FW",    "CORE_A",      1, 1000};
E(end+1,:) = {"INT_FW",    "CORE_B",      1, 1000};

%% -- Core redundancy link --
E(end+1,:) = {"CORE_A",    "CORE_B",    0.1, 10000};  % 10 Gbps inter-core

%% -- Terminal zone: devices -> access switches -> Core --
for s = 1:netScale
    sfx = "";
    if s > 1; sfx = "_T" + s; end
    for i = 1:nCI
        E(end+1,:) = {char("CI"+i+sfx),  char("SW_CI"+sfx), 0.2, 100};
    end
    for i = 1:nBD
        E(end+1,:) = {char("BD"+i+sfx),  char("SW_BD"+sfx), 0.2, 100};
    end
    for i = 1:nKS
        E(end+1,:) = {char("KS"+i+sfx),  char("SW_KS"+sfx), 0.2, 100};
    end
    % Access switches up to BOTH Core switches (redundant uplinks)
    E(end+1,:) = {char("SW_CI"+sfx),  "CORE_A", 1, 1000};
    E(end+1,:) = {char("SW_CI"+sfx),  "CORE_B", 1, 1000};
    E(end+1,:) = {char("SW_BD"+sfx),  "CORE_A", 1, 1000};
    E(end+1,:) = {char("SW_BD"+sfx),  "CORE_B", 1, 1000};
    E(end+1,:) = {char("SW_KS"+sfx),  "CORE_A", 1, 1000};
    E(end+1,:) = {char("SW_KS"+sfx),  "CORE_B", 1, 1000};
end

%% -- Gates zone: entry checkpoints + e-gates -> gate switch -> Core --
for s = 1:netScale
    sfx = "";
    if s > 1; sfx = "_G" + s; end
    for i = 1:nEntry
        E(end+1,:) = {char("ENTRY"+i+sfx), char("SW_GATE"+sfx), 0.2, 100};
    end
    for i = 1:nEG
        E(end+1,:) = {char("EG"+i+sfx),    char("SW_GATE"+sfx), 0.2, 100};
    end
    % Gate switch up to BOTH Core switches (redundant uplinks)
    E(end+1,:) = {char("SW_GATE"+sfx), "CORE_A", 1, 1000};
    E(end+1,:) = {char("SW_GATE"+sfx), "CORE_B", 1, 1000};
end

%% -- Admin zone: workstations + helpdesk -> admin switch --
for s = 1:netScale
    sfx = "";
    if s > 1; sfx = "_A" + s; end
    for i = 1:nStaff
        E(end+1,:) = {char("STAFF"+i+sfx), char("SW_ADMIN"+sfx), 0.2, 100};
    end
    E(end+1,:) = {char("HELPDESK"+sfx), char("SW_ADMIN"+sfx), 0.2, 100};

    % *** FLAT NETWORK (undefended): Admin switch connects DIRECTLY to Core ***
    % Module 10 (Defence Sets) will REMOVE these two flat edges and the attacker
    % will be FORCED through SW_ADMIN -> INT_FW -> CORE_A/B instead.
    E(end+1,:) = {char("SW_ADMIN"+sfx), "CORE_A", 1, 1000};  % <-- flat / undefended edge (removed by segmentation)
    E(end+1,:) = {char("SW_ADMIN"+sfx), "CORE_B", 1, 1000};  % <-- flat / undefended edge (removed by segmentation)
    % SW_ADMIN -> INT_FW: always present (undefended AND defended).
    % In the undefended case the attacker ignores it (flat path is shorter).
    % In the segmented case it becomes the ONLY Admin-to-Core path, forcing the
    % attacker through the firewall where detection probability is P.def.fwHopDetect.
    E(end+1,:) = {char("SW_ADMIN"+sfx), "INT_FW", 5, 500};   % <-- segmentation path (latency 5 ms = firewall overhead)
end

%% -- DataCentre zone: servers -> DC switch -> Core --
% DC switch to servers
E(end+1,:) = {"SW_DC",  "IDSRV",   0.1,  1000};  % identity server (target)
E(end+1,:) = {"SW_DC",  "CUPPS1",  0.1,  1000};
E(end+1,:) = {"SW_DC",  "CUPPS2",  0.1,  1000};
E(end+1,:) = {"SW_DC",  "AODB",    0.1,  1000};
E(end+1,:) = {"SW_DC",  "BACKUP",  0.1,   500};
% DC switch up to both Core switches
E(end+1,:) = {"SW_DC",  "CORE_A",  1,   10000};
E(end+1,:) = {"SW_DC",  "CORE_B",  1,   10000};

%% -- Partner zone: Core -> partner firewall -> airline backends --
% Partner firewall connects to BOTH Core switches (redundant, same as all other zones)
E(end+1,:) = {"CORE_A",   "PART_FW", 5,  500};   % partner firewall (redundant uplink to CORE_A)
E(end+1,:) = {"CORE_B",   "PART_FW", 5,  500};   % partner firewall (redundant uplink to CORE_B)
for i = 1:nAL
    E(end+1,:) = {char(al_names(i)), "PART_FW", 15, 50};  % WAN to airline
end

% =========================================================================
%% 4.  ASSEMBLE EDGE TABLE
% =========================================================================

src      = string(E(:,1));
dst      = string(E(:,2));
latency  = cell2mat(E(:,3));
capacity = cell2mat(E(:,4));

EdgeTable = table( ...
    cellstr([src, dst]), ...   % EndNodes column (cell array of char pairs)
    latency, ...
    capacity, ...
    'VariableNames', {'EndNodes','Latency','Capacity'});

% MATLAB graph() uses 'Weight' for shortest-path calculations
EdgeTable.Weight = EdgeTable.Latency;

fprintf('Total edges: %d\n', height(EdgeTable));

% =========================================================================
%% 5.  BUILD GRAPH
% =========================================================================

G = graph(EdgeTable, NodeTable);

% Quick sanity checks
assert(numnodes(G) >= 95, ...
    'Expected ~100 nodes; got %d. Check node arrays.', numnodes(G));
assert(numedges(G) >  50, ...
    'Too few edges; check edge list.');

fprintf('Graph ready: %d nodes, %d edges.\n', numnodes(G), numedges(G));

end  % function
