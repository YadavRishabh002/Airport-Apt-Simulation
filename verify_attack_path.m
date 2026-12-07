%% VERIFY_ATTACK_PATH
% Verification script for Module 6: Attack-Path Helper (attack_path.m)
%
% Tests:
%   1. Undefended shortest path exists (4 hops, 2.3 ms)
%   2. Undefended path bypasses firewalls (flat network)
%   3. Segmented path exists (5 hops, 7.3 ms)
%   4. Segmented path traverses INT_FW (cannot bypass firewall)
%   5. Edge removal verified (106 edges -> 104 edges in segmented graph)
%   6. Firewall hop probabilities correctly assigned in hopTable
%   7. Struct switch (.segmentation) matches boolean flag input
%
% Visualisation:
%   2-panel network plot showing the flat attack route vs the segmented firewall route.

clear; clc; close all;

fprintf('=================================================================\n');
fprintf('  VERIFY_ATTACK_PATH: Module 6 Test Runner\n');
fprintf('=================================================================\n\n');

%% 1. Load Parameters & Build Network
fprintf('Loading parameters from config_params()...\n');
P = config_params();

fprintf('Building airport network via build_airport_network()...\n');
G = build_airport_network();

%% 2. Evaluate Undefended vs Segmented Paths
fprintf('\n--- Computing Undefended Attack Path (Segmentation OFF) ---\n');
[pathU, latU, hopU, GU] = attack_path(G, P, false);
fprintf('Path:    %s\n', strjoin(pathU, ' -> '));
fprintf('Latency: %.2f ms | Hops: %d\n', latU, numel(pathU) - 1);
disp(hopU(:, {'HopNum', 'FromNode', 'ToNode', 'Latency_ms', 'IsFirewallHop', 'SuccessProb', 'DetectProb'}));

fprintf('--- Computing Defended Attack Path (Segmentation ON) ---\n');
[pathS, latS, hopS, GS] = attack_path(G, P, true);
fprintf('Path:    %s\n', strjoin(pathS, ' -> '));
fprintf('Latency: %.2f ms | Hops: %d\n', latS, numel(pathS) - 1);
disp(hopS(:, {'HopNum', 'FromNode', 'ToNode', 'Latency_ms', 'IsFirewallHop', 'SuccessProb', 'DetectProb'}));

%% 3. Run Assertion Checks
fprintf('--- Running Assertion Checks ---\n');

% Check 1: Undefended path validity
assert(numel(pathU) == 5, 'Check 1 Failed: Expected 5 nodes in undefended path.');
assert(abs(latU - 2.3) < 1e-4, 'Check 1 Failed: Expected 2.3 ms undefended latency, got %.2f.', latU);
fprintf('Check 1: Undefended path validity (4 hops, 2.3 ms) : OK\n');

% Check 2: Undefended path bypasses INT_FW
assert(~ismember("INT_FW", pathU), 'Check 2 Failed: Undefended path must not contain INT_FW.');
fprintf('Check 2: Undefended path bypasses INT_FW (flat)     : OK\n');

% Check 3: Segmented path validity
assert(numel(pathS) == 6, 'Check 3 Failed: Expected 6 nodes in segmented path.');
assert(abs(latS - 7.3) < 1e-4, 'Check 3 Failed: Expected 7.3 ms segmented latency, got %.2f.', latS);
fprintf('Check 3: Segmented path validity (5 hops, 7.3 ms)   : OK\n');

% Check 4: Segmented path traverses INT_FW
assert(ismember("INT_FW", pathS), 'Check 4 Failed: Segmented path must traverse INT_FW.');
fprintf('Check 4: Segmented path traverses INT_FW (enforced): OK\n');

% Check 5: Graph edge count difference
assert(numedges(GU) == 106, 'Check 5 Failed: Expected 106 edges in GU, got %d.', numedges(GU));
assert(numedges(GS) == 104, 'Check 5 Failed: Expected 104 edges in GS, got %d.', numedges(GS));
fprintf('Check 5: Edge removal (106 -> 104 edges)           : OK\n');

% Check 6: Firewall hop probability enforcement (exactly 1 firewall entry hop)
fwHopRow = hopS(hopS.IsFirewallHop, :);
assert(height(fwHopRow) == 1, ...
    'Check 6 Failed: Expected exactly 1 firewall hop in segmented path, got %d.', height(fwHopRow));
assert(fwHopRow.FromNode == "SW_ADMIN" && fwHopRow.ToNode == "INT_FW", ...
    'Check 6 Failed: Expected firewall hop SW_ADMIN -> INT_FW, got %s -> %s.', fwHopRow.FromNode, fwHopRow.ToNode);
assert(fwHopRow.SuccessProb == P.def.fwHopP, 'Check 6 Failed: fwHop SuccessProb mismatch.');
assert(fwHopRow.DetectProb  == P.def.fwHopDetect, 'Check 6 Failed: fwHop DetectProb mismatch.');
% Verify the hop leaving the firewall uses normal baseline probabilities
postFwHopRow = hopS(hopS.FromNode == "INT_FW", :);
assert(postFwHopRow.SuccessProb == P.hop.p && postFwHopRow.DetectProb == P.hop.detect, ...
    'Check 6 Failed: Hop leaving INT_FW must use normal baseline probabilities.');
fprintf('Check 6: Single firewall entry hop enforced (SW_ADMIN->INT_FW, P=0.05, Detect=0.50) : OK\n');

% Check 7: Struct defence switch input consistency
defSw.segmentation = true;
[pathStruct, latStruct] = attack_path(G, P, defSw);
assert(isequal(pathStruct, pathS) && abs(latStruct - latS) < 1e-4, ...
    'Check 7 Failed: Struct input did not produce identical result to boolean flag.');
fprintf('Check 7: Struct input switch compatibility          : OK\n');

% Check 8: 2-argument signature per spec: attack_path(G, defSwitches)
[path2Arg, lat2Arg] = attack_path(G, defSw);
assert(isequal(path2Arg, pathS) && abs(lat2Arg - latS) < 1e-4, ...
    'Check 8 Failed: 2-argument signature attack_path(G, defSwitches) failed.');
fprintf('Check 8: 2-arg signature attack_path(G, defSwitches) : OK\n');

fprintf('\nAll checks passed. Module 6 is working correctly.\n');

%% 4. Visualisation
fig = figure('Name', 'Module 6: Lateral Movement Attack Paths', ...
             'Color', 'w', 'Position', [100, 100, 1100, 520]);

% Zone colors
zones = string(G.Nodes.Zone);
uZones = unique(zones);
zoneColors = lines(numel(uZones));
nodeColorMap = zeros(numnodes(G), 3);
for z = 1:numel(uZones)
    idx = find(zones == uZones(z));
    for i = 1:numel(idx)
        nodeColorMap(idx(i), :) = zoneColors(z, :);
    end
end

% Subplot 1: Undefended (Flat Network)
subplot(1, 2, 1);
p1 = plot(GU, 'Layout', 'force', 'NodeColor', nodeColorMap, ...
          'MarkerSize', 5, 'EdgeColor', [0.75, 0.75, 0.75], 'LineWidth', 0.8);
highlight(p1, cellstr(pathU), 'EdgeColor', [0.85, 0.33, 0.10], 'LineWidth', 2.5, 'NodeColor', [0.85, 0.33, 0.10]);
highlight(p1, cellstr(P.foothold), 'NodeColor', [0.85, 0.33, 0.10], 'MarkerSize', 9);
highlight(p1, cellstr(P.targetServer), 'NodeColor', [0.64, 0.08, 0.18], 'MarkerSize', 9);
title(sprintf('Undefended: Flat Route (%.1f ms, 4 hops)\nBypasses Firewall', latU), 'FontSize', 10);
subtitle(strjoin(pathU, ' -> '), 'FontSize', 8);

% Subplot 2: Defended (Segmented Network)
subplot(1, 2, 2);
p2 = plot(GS, 'XData', p1.XData, 'YData', p1.YData, 'NodeColor', nodeColorMap, ...
          'MarkerSize', 5, 'EdgeColor', [0.75, 0.75, 0.75], 'LineWidth', 0.8);
highlight(p2, cellstr(pathS), 'EdgeColor', [0.00, 0.45, 0.74], 'LineWidth', 2.5, 'NodeColor', [0.00, 0.45, 0.74]);
highlight(p2, cellstr(P.foothold), 'NodeColor', [0.85, 0.33, 0.10], 'MarkerSize', 9);
highlight(p2, cellstr(P.targetServer), 'NodeColor', [0.64, 0.08, 0.18], 'MarkerSize', 9);
highlight(p2, {'INT_FW'}, 'NodeColor', [0.93, 0.69, 0.13], 'MarkerSize', 10);
title(sprintf('Defended: Segmented Route (%.1f ms, 5 hops)\nForced Through INT\\_FW', latS), 'FontSize', 10);
subtitle(strjoin(pathS, ' -> '), 'FontSize', 8);

fprintf('Figure opened: "Module 6: Lateral Movement Attack Paths"\n');

%% ---- Save Figure to "figures" Folder ----
if ~exist('figures', 'dir')
    mkdir('figures');
end
drawnow;
exportgraphics(fig, fullfile('figures', 'verify_attack_path.png'), 'Resolution', 300);
