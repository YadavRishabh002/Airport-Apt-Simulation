function demo_dashboard()
%DEMO_DASHBOARD  Interactive defence dashboard for the APT cyber-defence framework.
%
%   demo_dashboard
%
%   Opens a window where you tick any combination of the seven D3FEND /
%   ATT&CK defences and see, within a second or two, what happens to the
%   1,000-trial Monte Carlo campaign:
%       - attack success, detection and give-up rates
%       - where the campaign stops (steps S1..S6)
%       - expected passenger records exposed in System A (centralised store)
%         and System B (SSI / DigiYatra-like, 24 h purge)
%
%   This file only READS the existing, verified functions (config_params,
%   build_airport_network, generate_passengers, defence_sets, run_campaign).
%   It changes no model code and no results file.
%
%   Notes for the demo:
%     - run_campaign resets rng(P.seed) on every call, so every selection uses
%       the same random numbers (common random numbers). Differences between
%       selections are therefore caused by the defences, not by luck.
%     - Success and detection are identical in A and B by design; the two
%       systems differ in how much data a successful break-in exposes.
%
%   Base MATLAB only (uifigure / uiaxes). No toolboxes.

%% 1. Model inputs (same calls as run_experiment)
P   = config_params();
G   = build_airport_network();
PAX = generate_passengers(P);

%% 2. Defence list (labels and switch-struct field names from defence_sets.m)
labels = {'User training (M1017)', 'Multi-factor authentication', ...
          'Network segmentation', 'Honeytokens / decoy records', ...
          'Outbound egress filtering', 'Message authentication (signed gates)', ...
          'Inbound rate limiting'};
fields = {'userTraining', 'mfa', 'segmentation', 'honeytokens', ...
          'egressFilter', 'msgAuth', 'rateLimit'};
nDef = numel(fields);

cache = containers.Map('KeyType', 'char', 'ValueType', 'any');
base  = [];

%% 3. Build the window
fig = uifigure('Name', 'APT Cyber-Defence Dashboard', ...
               'Position', [60 60 1180 740], 'Color', 'w');
try
    fig.Theme = 'light';   % R2025a+ only; ignored on older releases
catch
end

main = uigridlayout(fig, [1 2]);
main.ColumnWidth = {280, '1x'};
main.BackgroundColor = [1 1 1];

left = uipanel(main, 'Title', 'Defences (tick to enable)', ...
               'BackgroundColor', [1 1 1], 'FontWeight', 'bold');
lg = uigridlayout(left, [nDef + 5, 1]);
lg.RowHeight = [repmat({26}, 1, nDef), {34, 34, 34, 44, '1x'}];
lg.BackgroundColor = [1 1 1];

cb = gobjects(1, nDef);
for i = 1:nDef
    cb(i) = uicheckbox(lg, 'Text', labels{i}, 'Value', false, ...
                       'ValueChangedFcn', @(~, ~) refresh());
end
btnReset = uibutton(lg, 'Text', 'Reset (all off = undefended)', ...
                    'ButtonPushedFcn', @(~, ~) setAll(false));
btnAll   = uibutton(lg, 'Text', 'Switch all defences on', ...
                    'ButtonPushedFcn', @(~, ~) setAll(true));
btnSave  = uibutton(lg, 'Text', 'Save snapshot to report_figures', ...
                    'ButtonPushedFcn', @(~, ~) saveSnap());
lblStatus = uilabel(lg, 'Text', 'Starting...', 'WordWrap', 'on', ...
                    'FontColor', [0.1 0.35 0.7]);
lblNote = uilabel(lg, 'WordWrap', 'on', 'VerticalAlignment', 'top', ...
    'FontColor', [0.35 0.35 0.35], 'Text', ...
    ['1,000 Monte Carlo trials per selection, seed ' num2str(P.seed) '. ' ...
     'Grey = undefended baseline, blue = your selection. ' ...
     'Success and detection are the same in System A and B by design; ' ...
     'the systems differ in the records a break-in exposes.']);

right = uigridlayout(main, [3 1]);
right.RowHeight = {'1x', '1x', 130};
right.BackgroundColor = [1 1 1];

ax1 = uiaxes(right);
ax1.Layout.Row = 1;
ax2 = uiaxes(right);
ax2.Layout.Row = 2;
lblSummary = uilabel(right, 'WordWrap', 'on', 'VerticalAlignment', 'top', ...
                     'FontSize', 13, 'Text', '');
lblSummary.Layout.Row = 3;

%% 4. Compute the undefended baseline, then draw
setStatus('Computing undefended baseline (System A and B)...');
base = evaluate(defence_sets("none"));
refresh();

%% ---------------- nested helpers ----------------
    function setAll(tf)
        for k = 1:nDef
            cb(k).Value = tf;
        end
        refresh();
    end

    function saveSnap()
        % Save a clean, report-ready PNG of the current selection.
        % Re-draws the two charts and the summary on an off-screen normal
        % figure (exportapp is unreliable for uifigures in MATLAB Online).
        if ~isvalid(fig)
            return;
        end
        f2 = [];
        try
            if ~exist('report_figures', 'dir')
                mkdir('report_figures');
            end
            def = defence_sets("none");
            tag = '';
            names = {};
            for k = 1:nDef
                def.(fields{k}) = logical(cb(k).Value);
                tag = [tag num2str(double(cb(k).Value))]; %#ok<AGROW>
                if cb(k).Value
                    names{end + 1} = labels{k}; %#ok<AGROW>
                end
            end
            if isempty(names)
                txt = 'none (undefended baseline)';
            elseif numel(names) == nDef
                txt = 'all seven (training, MFA, segmentation, honeytokens, egress, message auth, rate limit)';
            else
                txt = strjoin(names, ', ');
            end
            cur = evaluate(def);
            outFile = fullfile('report_figures', ['Demo_dashboard_' tag '.png']);

            f2 = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1100 860]);
            tl = tiledlayout(f2, 3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
            title(tl, ['Defences enabled: ' txt], 'Interpreter', 'none', 'FontWeight', 'bold', 'FontSize', 11);
            a1 = nexttile(tl);
            drawOutcomes(cur, a1);
            a2 = nexttile(tl);
            drawStops(cur, a2);
            a3 = nexttile(tl);
            axis(a3, 'off');
            text(a3, 0, 1, lblSummary.Text, 'VerticalAlignment', 'top', ...
                 'FontName', 'Courier', 'FontSize', 10, 'Interpreter', 'none');
            exportgraphics(f2, outFile, 'Resolution', 200, 'BackgroundColor', 'white');
            close(f2);
            setStatus(['Saved ' outFile]);
        catch ME
            if ~isempty(f2) && isvalid(f2)
                close(f2);
            end
            setStatus(['Could not save snapshot: ' ME.message]);
        end
    end

    function setStatus(msg)
        if isvalid(lblStatus)
            lblStatus.Text = msg;
            drawnow;
        else
            fprintf('%s\n', msg);
        end
    end

    function setEnabled(tf)
        state = 'off';
        if tf
            state = 'on';
        end
        for k = 1:nDef
            cb(k).Enable = state;
        end
        btnReset.Enable = state;
        btnAll.Enable = state;
    end

    function out = evaluate(def)
        % Run both systems for one defence-switch struct and summarise.
        key = '';
        for k = 1:nDef
            key(end + 1) = char('0' + double(def.(fields{k}))); %#ok<AGROW>
        end
        if isKey(cache, key)
            out = cache(key);
            return;
        end
        rA = run_campaign("System A", def, P, PAX, G);
        rB = run_campaign("System B", def, P, PAX, G);
        out.success  = 100 * rA.successRate;
        out.detected = 100 * rA.detectionRate;
        out.gaveUp   = 100 * rA.giveUpRate;
        out.recA     = rA.meanRecords;
        out.recB     = rB.meanRecords;
        out.blocked  = zeros(1, 6);
        for k = 1:6
            out.blocked(k) = 100 * mean(~rA.success & (rA.stopStep == k));
        end
        cache(key) = out;
    end

    function refresh()
        setEnabled(false);
        setStatus('Running 1,000-trial campaign...');
        def = defence_sets("none");
        nOn = 0;
        for k = 1:nDef
            def.(fields{k}) = logical(cb(k).Value);
            nOn = nOn + double(def.(fields{k}));
        end
        cur = evaluate(def);
        drawOutcomes(cur, ax1);
        drawStops(cur, ax2);
        drawSummary(cur);
        setStatus(sprintf('Done: %d of %d defences enabled.', nOn, nDef));
        setEnabled(true);
    end

    function drawOutcomes(cur, ax)
        cla(ax);
        M = [base.success base.detected base.gaveUp; ...
             cur.success  cur.detected  cur.gaveUp]';
        b = bar(ax, M);
        b(1).FaceColor = [0.6 0.6 0.6];
        b(2).FaceColor = [0.00 0.45 0.74];
        for s = 1:2
            xe = b(s).XEndPoints;
            ye = b(s).YEndPoints;
            for j = 1:numel(xe)
                text(ax, xe(j), ye(j) + 3, sprintf('%.1f%%', M(j, s)), ...
                     'HorizontalAlignment', 'center', 'FontSize', 10);
            end
        end
        ax.XTick = 1:3;
        ax.XTickLabel = {'Attack succeeds', 'Attacker detected', 'Attacker gives up'};
        ax.TickLabelInterpreter = 'none';
        ylim(ax, [0 110]);
        ylabel(ax, 'Share of trials (%)');
        title(ax, 'Campaign outcome (System A and B identical)');
        legend(ax, {'Undefended baseline', 'Your selection'}, ...
               'Location', 'northeast');
        grid(ax, 'on');
    end

    function drawStops(cur, ax)
        cla(ax);
        D = [base.blocked base.success; cur.blocked cur.success];
        b = barh(ax, D, 'stacked');
        cols = [0.85 0.33 0.10; 0.93 0.69 0.13; 0.49 0.18 0.56; ...
                0.30 0.75 0.93; 0.64 0.08 0.18; 0.00 0.45 0.74; ...
                0.13 0.65 0.35];
        for s = 1:7
            b(s).FaceColor = cols(s, :);
        end
        ax.YTick = [1 2];
        ax.YTickLabel = {'Undefended', 'Your selection'};
        ax.TickLabelInterpreter = 'none';
        xlim(ax, [0 100]);
        xlabel(ax, 'Share of trials (%)');
        title(ax, 'Where the campaign stops (S1 Initial Access ... S6 Exfiltration)');
        legend(ax, {'Stopped S1', 'Stopped S2', 'Stopped S3', 'Stopped S4', ...
                     'Stopped S5', 'Stopped S6', 'Success'}, ...
               'Location', 'eastoutside');
        grid(ax, 'on');
    end

    function drawSummary(cur)
        chgA = pctChange(cur.recA, base.recA);
        chgB = pctChange(cur.recB, base.recB);
        lblSummary.Text = { ...
            sprintf('Expected records exposed per campaign (all trials):'), ...
            sprintf('   System A (centralised store):  %8.0f   (undefended %.0f, change %s)', ...
                    cur.recA, base.recA, chgA), ...
            sprintf('   System B (SSI, 24 h purge):    %8.0f   (undefended %.0f, change %s)', ...
                    cur.recB, base.recB, chgB), ...
            gapLine(cur)};
    end

    function s = gapLine(cur)
        if cur.recA < 1
            s = '   Under this selection almost no records are exposed in either system.';
        else
            s = sprintf('   System B holds %.1f%% fewer records than System A under this selection.', ...
                        100 * (1 - cur.recB / cur.recA));
        end
    end

    function s = pctChange(now, was)
        if was <= 0
            s = 'n/a';
        else
            s = sprintf('%+.1f%%', 100 * (now - was) / was);
        end
    end

end
