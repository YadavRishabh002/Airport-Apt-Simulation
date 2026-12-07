%% verify_network.m
%  Run this AFTER build_airport_network.m is on your MATLAB path.
%  It builds the graph, prints a node summary, and plots the topology
%  with every zone coloured differently.
%
%  HOW TO RUN ON MATLAB ONLINE:
%    1. Upload both  build_airport_network.m  and  verify_network.m
%       to the same MATLAB Drive folder (e.g. PRJ-Cyber/APT_Framework/).
%    2. In the MATLAB Online editor, open verify_network.m and press Run,
%       OR paste the whole script into the Command Window.
%    3. MATLAB will open a figure window with the coloured graph.

clear; clc;

%% ---- Build the graph ----
G = build_airport_network();

%% ---- Print a summary table ----
% Count nodes per zone
zones    = string(G.Nodes.Zone);
uZones   = unique(zones);
fprintf('\n%-15s  Nodes\n', 'Zone');
fprintf('%-15s  -----\n',  '----');
for z = uZones'
    fprintf('%-15s  %d\n', z, sum(zones == z));
end
fprintf('%-15s  %d\n', 'TOTAL', numnodes(G));

%% ---- Pass/fail checks (added 27 Nov 2026) ----
assert(numnodes(G) == 98,  'Expected 98 nodes, got %d.',  numnodes(G));
assert(numedges(G) == 106, 'Expected 106 links, got %d.', numedges(G));
expZ = dictionary(["Admin","Core","DMZ","DataCentre","Gates","Internet","Partner","Terminal"], [14 2 4 6 24 2 5 41]);
for z = uZones'
    assert(sum(zones == z) == expZ(z), 'Zone %s: expected %d nodes, got %d.', z, expZ(z), sum(zones == z));
end
fprintf('Checks: 98 nodes, 106 links, zone counts match : OK\n');

%% ---- Assign a colour to each zone ----
% Each zone gets one RGB triple.
zoneColorMap = dictionary( ...
    ["Internet","DMZ","Core","Terminal","Gates","Admin","DataCentre","Partner"], ...
    {[0.8 0.1 0.1], ...   % red      – Internet (untrusted)
     [1.0 0.6 0.0], ...   % orange   – DMZ
     [0.5 0.5 0.5], ...   % grey     – Core switches
     [0.2 0.6 1.0], ...   % blue     – Terminal
     [0.0 0.7 0.3], ...   % green    – Gates
     [0.9 0.9 0.2], ...   % yellow   – Admin (flat-network risk zone)
     [0.5 0.0 0.8], ...   % purple   – DataCentre (contains IDSRV target)
     [0.3 0.8 0.8]});     % cyan     – Partner

% Build per-node colour matrix (Nx3)
nN = numnodes(G);
nodeColors = zeros(nN, 3);
for k = 1:nN
    nodeColors(k,:) = zoneColorMap{zones(k)};
end

%% ---- Plot ----
fig = figure('Name','Airport Network – coloured by Zone', 'NumberTitle','off', ...
       'Position',[100 100 1200 750]);

h = plot(G, ...
    'Layout',    'layered', ...
    'NodeColor', nodeColors, ...
    'MarkerSize', 7, ...
    'EdgeColor', [0.6 0.6 0.6], ...
    'EdgeAlpha', 0.6, ...
    'NodeLabel', G.Nodes.Name);

title('Airport Network Topology – Zones coloured (Module 2)', 'FontSize', 14);
axis off;

%% ---- Add a legend (one dummy plot per zone) ----
hold on;
legendHandles = gobjects(numel(uZones), 1);
for i = 1:numel(uZones)
    c = zoneColorMap{uZones(i)};
    legendHandles(i) = plot(NaN, NaN, 'o', ...
        'MarkerFaceColor', c, 'MarkerEdgeColor', c, ...
        'MarkerSize', 8, 'DisplayName', uZones(i));
end
legend(legendHandles, 'Location','bestoutside', 'FontSize', 10);
hold off;

%% ---- Highlight the attack path nodes ----
% Colour STAFF1 (phished foothold) and IDSRV (target) with black rings
highlight(h, {'STAFF1'}, 'MarkerSize', 12, 'NodeColor', [1 1 1], ...
    'NodeFontSize', 9);
highlight(h, {'IDSRV'},  'MarkerSize', 12, 'NodeColor', [1 1 1], ...
    'NodeFontSize', 9);

fprintf('\nFigure open.  STAFF1 = phished foothold.  IDSRV = attacker target.\n');

%% ---- Verify shortest path exists (undefended) ----
[p, d] = shortestpath(G, 'STAFF1', 'IDSRV');
fprintf('\nUndefended shortest path  STAFF1 -> IDSRV  (%.1f ms latency):\n', d);
fprintf('  %s\n', strjoin(string(p), ' -> '));

%% ---- Save Figure to "figures" Folder ----
if ~exist('figures', 'dir')
    mkdir('figures');
end
drawnow;
exportgraphics(fig, fullfile('figures', 'verify_network.png'), 'Resolution', 300);
