function demo_attack_live(preset, outcome, nth, recordVideo)
%DEMO_ATTACK_LIVE  Animated replay of one APT campaign on the 98-node airport network.
%
%   demo_attack_live                       % undefended, a successful attack
%   demo_attack_live("segmentation_only", "detected")
%   demo_attack_live("mfa_only", "gaveup")
%   demo_attack_live("none", "success", 2) % the 2nd successful trial
%   demo_attack_live("none", "success", 1, true)   % also saves a video
%
%   Inputs (all optional)
%     preset       any name from defence_sets, e.g. "none", "training_only",
%                  "mfa_only", "segmentation_only", "honeytokens_only",
%                  "egress_only", "msgauth_only", "ratelimit_only", "all"
%     outcome      "success"  - a trial where the attacker exfiltrates the data
%                  "detected" - a trial where the attacker is detected
%                  "gaveup"   - a trial where the attacker gives up (no detection)
%     nth          which matching trial to replay (default 1)
%     recordVideo  true = also save demo_videos/attack_<preset>_<outcome>.mp4
%                  (falls back to .avi if MP4 is not supported on this system)
%
%   How it works
%     The verified Monte Carlo run (run_campaign, System A, seed P.seed) is
%     executed first. One real trial with the requested outcome is then picked
%     and replayed on the network graph, step by step:
%       S1 Initial Access -> S2 Persistence -> S3 Discovery -> S4 Lateral
%       Movement -> S5 Collection -> S6 Exfiltration.
%     The step at which the campaign ends and how it ends (success, detected,
%     gave up) are the real recorded values of that trial.
%
%   Honest limits (also shown on the figure)
%     - This is ONE illustrative trial. The 1,000-trial statistics are the result.
%     - run_campaign records the step where a trial ended but not which hop of
%       the lateral-movement path failed, so for a stop at S4 the failing hop is
%       chosen for display only (under segmentation, the firewall hop).
%
%   This file only READS the existing, verified functions. It changes no model
%   code and no results file. Base MATLAB only, no toolboxes.

%% 1. Arguments
if nargin < 1 || isempty(preset),      preset = "none";    end
if nargin < 2 || isempty(outcome),     outcome = "success"; end
if nargin < 3 || isempty(nth),         nth = 1;            end
if nargin < 4 || isempty(recordVideo), recordVideo = false; end
preset  = string(preset);
outcome = lower(string(outcome));

%% 2. Run the verified campaign and pick one real trial
P   = config_params();
G   = build_airport_network();
PAX = generate_passengers(P);
def = defence_sets(preset);

r = run_campaign("System A", preset, P, PAX, G);

switch outcome
    case "success"
        cand = find(r.success);
    case "detected"
        cand = find(r.detected);
    case "gaveup"
        cand = find(r.gaveUp);
    otherwise
        error('demo_attack_live:BadOutcome', ...
              'outcome must be "success", "detected" or "gaveup".');
end
if isempty(cand)
    error('demo_attack_live:NoSuchTrial', ...
          ['No "%s" trial exists for preset "%s" in the %d-trial run ' ...
           '(success %.1f%%, detected %.1f%%, gave up %.1f%%). Try another outcome.'], ...
          outcome, preset, P.nTrials, 100*r.successRate, ...
          100*r.detectionRate, 100*r.giveUpRate);
end
t         = cand(min(nth, numel(cand)));
stopStep  = r.stopStep(t);
isSuccess = r.success(t);
isDet     = r.detected(t);

foothold = char(P.foothold);
target   = char(P.targetServer);

%% 3. Routes used in the animation
[lat, ~, ~, Gact] = attack_path(G, P, def);                % lateral route + active graph (segmentation aware)
lat = string(lat);
p1  = string(shortestpath(Gact, 'C2_SERVER', foothold));   % entry route, never uses removed links
ex  = string(shortestpath(Gact, target, 'C2_SERVER'));     % exfiltration route

%% 4. Zone-based layout (one column group per zone)
zones = {'Internet', 'DMZ', 'Core', 'Terminal', 'Gates', 'Admin', 'DataCentre', 'Partner'};
zx    = [0, 1.2, 2.4, 4.0, 5.6, 7.2, 8.8, 10.4];
nN = numnodes(G);
X  = zeros(nN, 1);
Y  = zeros(nN, 1);
nrow = 12;
for zi = 1:numel(zones)
    idx = find(strcmp(G.Nodes.Zone, zones{zi}));
    n = numel(idx);
    for k = 1:n
        c   = ceil(k / nrow);
        rr  = mod(k - 1, nrow);
        cnt = min(nrow, n - (c - 1) * nrow);
        X(idx(k)) = zx(zi) + 0.55 * (c - 1);
        Y(idx(k)) = (cnt - 1) / 2 - rr;
    end
end

%% 5. Figure and static network drawing
fig = figure('Color', 'w', 'Position', [60 50 1320 780], ...
             'Name', 'APT attack replay', 'NumberTitle', 'off');
ax = axes(fig);
h = plot(ax, G, 'XData', X, 'YData', Y, 'NodeLabel', {}, ...
         'NodeColor', [0.62 0.62 0.62], 'EdgeColor', [0.80 0.80 0.80], ...
         'MarkerSize', 4, 'LineWidth', 0.8);
hold(ax, 'on');
ax.XTick = []; ax.YTick = []; ax.XColor = 'none'; ax.YColor = 'none';
ax.Box = 'off';
xlim(ax, [-0.7 11.9]);
ylim(ax, [min(Y) - 1.6, max(Y) + 2.4]);

for zi = 1:numel(zones)
    text(ax, zx(zi), max(Y) + 1.1, zones{zi}, 'FontWeight', 'bold', ...
         'FontSize', 10, 'Color', [0.25 0.25 0.25]);
end

keyNames = {'C2_SERVER', 'EXT_FW', 'MAIL_RELAY', 'INT_FW', 'CORE_A', ...
            'SW_ADMIN', foothold, 'SW_DC', target};
keyNames = unique(keyNames, 'stable');
keyIdx = findnode(G, keyNames);
labelnode(h, keyIdx, strrep(keyNames, '_', '\_'));   % escape _ so it is not read as a subscript
highlight(h, keyNames, 'MarkerSize', 7, 'NodeColor', [0.35 0.35 0.35]);

if def.segmentation
    highlight(h, 'SW_ADMIN', 'CORE_A', 'EdgeColor', [0.85 0.10 0.10], ...
              'LineStyle', ':', 'LineWidth', 2);
    highlight(h, 'SW_ADMIN', 'CORE_B', 'EdgeColor', [0.85 0.10 0.10], ...
              'LineStyle', ':', 'LineWidth', 2);
    text(ax, 3.0, min(Y) - 0.9, ...
         'Red dotted links = direct Admin-to-Core shortcuts removed by network segmentation', ...
         'Color', [0.85 0.10 0.10], 'FontSize', 9);
end

stepCols = [0.85 0.33 0.10; 0.93 0.69 0.13; 0.49 0.18 0.56; ...
            0.30 0.75 0.93; 0.64 0.08 0.18; 0.00 0.45 0.74];
stepNames = {'Initial Access (T1566.001, spearphishing)', ...
             'Persistence (T1078, valid accounts)', ...
             'Discovery (T1046, network service discovery)', ...
             'Lateral Movement (T1021, remote services)', ...
             'Collection (T1213, data from repositories)', ...
             'Exfiltration (T1041, over C2 channel)'};

on = {};
fn = {'userTraining', 'mfa', 'segmentation', 'honeytokens', 'egressFilter', ...
      'msgAuth', 'rateLimit'};
for k = 1:numel(fn)
    if def.(fn{k})
        on{end + 1} = fn{k}; %#ok<AGROW>
    end
end
if isempty(on)
    onTxt = 'none (undefended)';
else
    onTxt = strjoin(on, ', ');
end
statTxt = sprintf('Whole 1,000-trial run: %.1f%% succeed, %.1f%% detected, %.1f%% give up.', ...
                  100 * r.successRate, 100 * r.detectionRate, 100 * r.giveUpRate);
xlabel(ax, sprintf(['Illustrative single trial (#%d) replayed from the verified Monte Carlo run. ' ...
                    'The statistics, not one trial, are the result.   %s'], t, statTxt), ...
       'Color', [0.3 0.3 0.3], 'FontSize', 10, 'Visible', 'on');
ax.XLabel.Visible = 'on';
setTitle(sprintf('System A  |  defences: %s  |  requested outcome: %s', onTxt, outcome), ...
         [0.1 0.1 0.1]);

%% 6. Optional video
vw = [];
fps = 10;
if recordVideo
    if ~exist('demo_videos', 'dir')
        mkdir('demo_videos');
    end
    base = fullfile('demo_videos', sprintf('attack_%s_%s', preset, outcome));
    try
        vw = VideoWriter(base, 'MPEG-4');
        vw.FrameRate = fps;
        open(vw);
    catch
        vw = VideoWriter(base, 'Motion JPEG AVI');
        vw.FrameRate = fps;
        open(vw);
    end
end

%% 7. Replay the campaign
holdFrames(1.5);
for k = 1:stopStep
    stepOK = (k < stopStep) || isSuccess;
    setTitle(sprintf('Step %d of 6:  %s', k, stepNames{k}), stepCols(k, :));
    holdFrames(0.8);
    switch k
        case 1
            if stepOK
                animatePath(p1, stepCols(k, :), inf);
            else
                animatePath(p1, stepCols(k, :), 2);
                failAt('MAIL_RELAY');
            end
        case 2
            if stepOK
                highlight(h, foothold, 'NodeColor', stepCols(k, :), 'MarkerSize', 12);
                holdFrames(1.0);
            else
                failAt(foothold);
            end
        case 3
            if stepOK
                nb = nearest(G, findnode(G, foothold), 2);
                highlight(h, nb, 'NodeColor', stepCols(k, :), 'MarkerSize', 6);
                highlight(h, foothold, 'NodeColor', stepCols(2, :), 'MarkerSize', 12);
                holdFrames(1.2);
            else
                failAt(foothold);
            end
        case 4
            if stepOK
                animatePath(lat, stepCols(k, :), inf);
            else
                nH = numel(lat) - 1;
                hopFail = 1 + floor(rand(RandStream('mt19937ar', 'Seed', t)) * nH);
                if def.segmentation
                    iFw = find(lat == "INT_FW", 1);
                    if ~isempty(iFw)
                        hopFail = iFw - 1;    % attacker stalls at the hop into the firewall
                    end
                end
                hopFail = max(1, min(nH, hopFail));
                animatePath(lat, stepCols(k, :), hopFail - 1);
                failAt(char(lat(hopFail)));
            end
        case 5
            if stepOK
                highlight(h, target, 'NodeColor', stepCols(k, :), 'MarkerSize', 13);
                holdFrames(1.2);
            else
                failAt(target);
            end
        case 6
            if stepOK
                animatePath(ex, stepCols(k, :), inf);
            else
                iE = find(ex == "EXT_FW", 1);
                if isempty(iE)
                    failAt(target);
                else
                    animatePath(ex, stepCols(k, :), max(0, iE - 2));
                    failAt('EXT_FW');
                end
            end
    end
    if ~stepOK
        break;
    end
end

%% 8. Final banner
if isSuccess
    setTitle('RESULT: ATTACK SUCCEEDED. Identity data exfiltrated to the attacker.', ...
             [0.13 0.55 0.30]);
elseif isDet
    setTitle(sprintf('RESULT: ATTACK STOPPED. Attacker DETECTED during step %d (%s).', ...
                     stopStep, firstWord(stepNames{stopStep})), [0.75 0.05 0.05]);
else
    setTitle(sprintf('RESULT: ATTACK STOPPED. Attacker GAVE UP during step %d (%s).', ...
                     stopStep, firstWord(stepNames{stopStep})), [0.80 0.50 0.00]);
end
holdFrames(2.5);

% Save the final frame as a clean PNG for the report (no browser window around it)
if ~exist('report_figures', 'dir')
    mkdir('report_figures');
end
snapPath = fullfile('report_figures', sprintf('Demo_attack_%s_%s.png', preset, outcome));
try
    exportgraphics(fig, snapPath, 'Resolution', 200, 'BackgroundColor', 'white');
    fprintf('Saved final frame: %s\n', snapPath);
catch
    fprintf('Could not save the final frame to %s\n', snapPath);
end

if ~isempty(vw)
    close(vw);
    fprintf('Saved video: %s\n', fullfile(vw.Path, vw.Filename));
end

%% ---------------- nested helpers ----------------
    function setTitle(txt, col)
        title(ax, txt, 'Color', col, 'FontSize', 13, 'FontWeight', 'bold', ...
              'Interpreter', 'none');
    end

    function holdFrames(sec)
        drawnow;
        if isempty(vw)
            pause(sec);
        else
            fr = getframe(fig);
            for q = 1:max(1, round(sec * fps))
                writeVideo(vw, fr);
            end
        end
    end

    function animatePath(nodes, col, maxHops)
        nHop = min(numel(nodes) - 1, maxHops);
        if nHop >= 1
            highlight(h, char(nodes(1)), 'NodeColor', col, 'MarkerSize', 9);
        end
        for q = 1:nHop
            u = char(nodes(q));
            v = char(nodes(q + 1));
            highlight(h, u, v, 'EdgeColor', col, 'LineWidth', 3.5);
            highlight(h, {u, v}, 'NodeColor', col, 'MarkerSize', 9);
            holdFrames(0.55);
        end
    end

    function failAt(nodeName)
        id = findnode(G, nodeName);
        if isDet
            c = [0.80 0.00 0.00];
            msg = 'DETECTED';
        else
            c = [0.85 0.55 0.00];
            msg = 'ATTACKER GIVES UP';
        end
        highlight(h, nodeName, 'NodeColor', c, 'MarkerSize', 15, 'Marker', 's');
        yo = 0.9;
        if Y(id) > max(Y) - 1.5
            yo = -0.9;      % label below the node when it is near the top header row
        end
        text(ax, X(id), Y(id) + yo, msg, 'Color', c, 'FontWeight', 'bold', ...
             'FontSize', 12, 'HorizontalAlignment', 'center', ...
             'BackgroundColor', 'w', 'EdgeColor', c);
        holdFrames(1.5);
    end

    function w = firstWord(s)
        w = strtok(s);
    end

end
