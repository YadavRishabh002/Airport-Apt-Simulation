%MAKE_NETWORK_FIGURE  Report Figure 4.2: the 98-node airport network built by
%   build_airport_network, with the flat and segmented STAFF1 -> IDSRV attack
%   paths returned by attack_path highlighted.
%
%   Read-only: uses the verified functions and changes no result.
%   Output: report_figures/Fig4_2_network_paths.png
%   Base MATLAB only. Added 27 Nov 2026 to replace a hand-drawn schematic
%   with a figure produced directly by the model code.

P = config_params();
G = build_airport_network(P);
[pathU, latU, ~, GU] = attack_path(G, P, false);   % flat (undefended)
[pathS, latS, ~, GS] = attack_path(G, P, true);    % segmented

% ---- colour every node by its zone ----
zones = string(G.Nodes.Zone);
zList = ["Internet","DMZ","Core","Terminal","Gates","Admin","DataCentre","Partner"];
zCol  = [0.80 0.15 0.15; 0.95 0.55 0.10; 0.40 0.40 0.40; 0.20 0.55 0.90; ...
         0.15 0.65 0.30; 0.85 0.70 0.05; 0.50 0.20 0.75; 0.25 0.70 0.70];
nodeCol = zeros(numnodes(G), 3);
for z = 1:numel(zList)
    idx = zones == zList(z);
    nodeCol(idx, :) = repmat(zCol(z, :), sum(idx), 1);
end

% ---- label only the important nodes (underscores escaped for TeX) ----
names  = string(G.Nodes.Name);
keyN   = ["STAFF1","SW_ADMIN","INT_FW","EXT_FW","CORE_A","CORE_B","SW_DC", ...
          "IDSRV","C2_SERVER","SW_GATE","SW_CI","SW_BD","SW_KS","PART_FW"];
labels = strings(numel(names), 1);
isKey  = ismember(names, keyN);
labels(isKey) = strrep(names(isKey), "_", "\_");
% CORE_A and CORE_B are drawn on the same spot (identical links), so label them once
labels(names == "CORE_A") = "CORE\_A / CORE\_B";
labels(names == "CORE_B") = "";

% Two networks stacked vertically (changed 3 Dec 2026) so each prints at full page width
fig = figure('Color', 'w', 'Position', [100 100 1100 1350]);
tl  = tiledlayout(fig, 2, 1, 'Padding', 'compact', 'TileSpacing', 'compact');

% ---- tile 1: flat network ----
ax1 = nexttile(tl);
rng(P.seed);
p1 = plot(ax1, GU, 'Layout', 'force', 'NodeColor', nodeCol, 'MarkerSize', 5, ...
          'EdgeColor', [0.80 0.80 0.80], 'LineWidth', 0.8, ...
          'NodeLabel', cellstr(labels), 'NodeFontSize', 9);
highlight(p1, cellstr(pathU), 'EdgeColor', [0.85 0.20 0.10], 'LineWidth', 3);
highlight(p1, cellstr(pathU), 'MarkerSize', 8);
axis(ax1, 'off');
title(ax1, sprintf('Flat network: %d hops, %.1f ms', numel(pathU) - 1, latU), 'Interpreter', 'none');
subtitle(ax1, strjoin(pathU, ' > '), 'Interpreter', 'none');

% ---- tile 2: segmented network (same node positions) ----
ax2 = nexttile(tl);
p2 = plot(ax2, GS, 'XData', p1.XData, 'YData', p1.YData, 'NodeColor', nodeCol, ...
          'MarkerSize', 5, 'EdgeColor', [0.80 0.80 0.80], 'LineWidth', 0.8, ...
          'NodeLabel', cellstr(labels), 'NodeFontSize', 9);
highlight(p2, cellstr(pathS), 'EdgeColor', [0.00 0.45 0.74], 'LineWidth', 3);
highlight(p2, cellstr(pathS), 'MarkerSize', 8);
axis(ax2, 'off');
title(ax2, sprintf('Segmented network: %d hops, %.1f ms (through INT_FW)', numel(pathS) - 1, latS), 'Interpreter', 'none');
subtitle(ax2, strjoin(pathS, ' > '), 'Interpreter', 'none');

% ---- zone legend ----
hold(ax2, 'on');
h = gobjects(numel(zList), 1);
for z = 1:numel(zList)
    h(z) = plot(ax2, NaN, NaN, 'o', 'MarkerFaceColor', zCol(z, :), ...
                'MarkerEdgeColor', zCol(z, :), 'MarkerSize', 7, ...
                'DisplayName', sprintf('%s (%d)', zList(z), sum(zones == zList(z))));
end
hold(ax2, 'off');
lg = legend(ax2, h, 'FontSize', 10);
lg.Layout.Tile = 'east';   % one legend beside both networks, both tiles keep the same width

if ~exist('report_figures', 'dir'); mkdir('report_figures'); end
drawnow;
exportgraphics(fig, fullfile('report_figures', 'Fig4_2_network_paths.png'), 'Resolution', 300);
fprintf('Saved report_figures/Fig4_2_network_paths.png (%d nodes, %d links)\n', numnodes(G), numedges(G));
