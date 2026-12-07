%RUN_SCALING  Network-scaling experiment (Addition A).
%
%   Tests netScale = [1 2 4 8]. Records:
%     nodes, edges, flat path hops STAFF1->IDSRV, segmented path hops,
%     System A success rate for presets "none" and "segmentation_only",
%     and wall-clock runtime per scale.
%
%   Saves results/scaling.mat and report_figures/Fig10.png.
%   Outputs a formatted table to the console.

fprintf('\n=== run_scaling.m  (Addition A) ===\n');

% ---- setup dirs ----
if ~exist('results',       'dir'); mkdir('results');       end
if ~exist('report_figures','dir'); mkdir('report_figures'); end

scales    = [1 2 4 8];
nScales   = numel(scales);

sc_nodes       = zeros(1, nScales);
sc_edges       = zeros(1, nScales);
sc_hopsFlat    = zeros(1, nScales);
sc_hopsSeg     = zeros(1, nScales);
sc_successNone = zeros(1, nScales);
sc_successSeg  = zeros(1, nScales);
sc_runtime     = zeros(1, nScales);

for k = 1:nScales
    ns = scales(k);
    t0 = tic;

    % Build params with this scale
    P = config_params();
    P.netScale = ns;
    rng(P.seed);

    G   = build_airport_network(P);
    PAX = generate_passengers(P);

    sc_nodes(k) = numnodes(G);
    sc_edges(k) = numedges(G);

    % Flat path hops (no segmentation)
    defNone = defence_sets('none');
    [~, ~, htFlat] = attack_path(G, P, defNone);
    sc_hopsFlat(k) = height(htFlat);

    % Segmented path hops
    defSeg = defence_sets('segmentation_only');
    [~, ~, htSeg] = attack_path(G, P, defSeg);
    sc_hopsSeg(k) = height(htSeg);

    % System A success rates
    rNone = run_campaign('System A', 'none',               P, PAX, G);
    rSeg  = run_campaign('System A', 'segmentation_only',  P, PAX, G);
    sc_successNone(k) = rNone.successRate;
    sc_successSeg(k)  = rSeg.successRate;

    sc_runtime(k) = toc(t0);

    fprintf('  scale=%d  nodes=%d  edges=%d  hopsFlat=%d  hopsSeg=%d  succNone=%.3f  succSeg=%.3f  t=%.1fs\n', ...
        ns, sc_nodes(k), sc_edges(k), sc_hopsFlat(k), sc_hopsSeg(k), ...
        sc_successNone(k), sc_successSeg(k), sc_runtime(k));
end

% ---- Print table ----
fprintf('\n%-8s  %6s  %6s  %9s  %8s  %10s  %10s  %8s\n', ...
    'Scale','Nodes','Edges','HopsFlat','HopsSeg','SuccNone','SuccSeg','Runtime_s');
fprintf('%s\n', repmat('-',1,78));
for k = 1:nScales
    fprintf('%-8d  %6d  %6d  %9d  %8d  %10.4f  %10.4f  %8.2f\n', ...
        scales(k), sc_nodes(k), sc_edges(k), sc_hopsFlat(k), sc_hopsSeg(k), ...
        sc_successNone(k), sc_successSeg(k), sc_runtime(k));
end

% ---- Save results ----
save('results/scaling.mat', 'scales', 'sc_nodes', 'sc_edges', ...
    'sc_hopsFlat', 'sc_hopsSeg', 'sc_successNone', 'sc_successSeg', 'sc_runtime');
fprintf('\nSaved results/scaling.mat\n');

% ---- Fig10 ----
fig10 = figure('Visible','off','Position',[100 100 1000 420]);

% Tile 1: nodes vs hops (flat vs segmented)
subplot(1,2,1);
plot(sc_nodes, sc_hopsFlat, 'b-o', 'LineWidth', 1.5, 'MarkerSize', 7, 'DisplayName', 'Flat (none)');
hold on;
plot(sc_nodes, sc_hopsSeg,  'r-s', 'LineWidth', 1.5, 'MarkerSize', 7, 'DisplayName', 'Segmented');
xlabel('Network nodes');
ylabel('Path hops STAFF1 \rightarrow IDSRV');
title('Fig 10a – Nodes vs Hop Count');
legend('Location','northwest');
grid on;

% Tile 2: nodes vs runtime
subplot(1,2,2);
plot(sc_nodes, sc_runtime, 'k-^', 'LineWidth', 1.5, 'MarkerSize', 7);
xlabel('Network nodes');
ylabel('Wall-clock runtime (s)');
title('Fig 10b – Nodes vs Runtime');
grid on;

drawnow;
exportgraphics(fig10, 'report_figures/Fig10.png', 'Resolution', 300);
fprintf('Saved report_figures/Fig10.png\n');
close(fig10);

fprintf('=== run_scaling.m complete ===\n\n');
