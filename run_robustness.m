%RUN_ROBUSTNESS  Parameter-robustness experiment (Addition B).
%
%   For each of 9 parameters, sets value to 0.5x and 1.5x (clipped [0,1]).
%   Runs System A for 6 defence presets (1000 trials each).
%   Metric: expected records = successRate x meanRecordsOnSuccess.
%
%   Saves results/robustness.mat and report_figures/Fig11.png (tornado chart
%   of segmentation's % reduction in expected records vs baseline).

fprintf('\n=== run_robustness.m  (Addition B) ===\n');

if ~exist('results',       'dir'); mkdir('results');       end
if ~exist('report_figures','dir'); mkdir('report_figures'); end

P0  = config_params();
PAX = generate_passengers(P0);
G   = build_airport_network(P0);

presets = {'none','training_only','mfa_only','segmentation_only', ...
           'honeytokens_only','egress_only'};
nPresets = numel(presets);

% --- parameter definitions ---
% Each entry: {display_label, getter_fn, setter_fn}
paramDefs = {
    'step1.p',           @(P) P.step1.p,           @(P,v) setfield_nested(P,'step1','p',v);
    'step2.p',           @(P) P.step2.p,           @(P,v) setfield_nested(P,'step2','p',v);
    'hop.p',             @(P) P.hop.p,             @(P,v) setfield_nested(P,'hop','p',v);
    'step6.p',           @(P) P.step6.p,           @(P,v) setfield_nested(P,'step6','p',v);
    'def.trainingPFactor',@(P) P.def.trainingPFactor,@(P,v) setfield_nested(P,'def','trainingPFactor',v);
    'def.mfaP',          @(P) P.def.mfaP,          @(P,v) setfield_nested(P,'def','mfaP',v);
    'def.fwHopP',        @(P) P.def.fwHopP,        @(P,v) setfield_nested(P,'def','fwHopP',v);
    'def.honeyDetect',   @(P) P.def.honeyDetect,   @(P,v) setfield_nested(P,'def','honeyDetect',v);
    'def.egressPFactor', @(P) P.def.egressPFactor, @(P,v) setfield_nested(P,'def','egressPFactor',v);
};
nParams = size(paramDefs, 1);
paramLabels = paramDefs(:,1);

% Results storage: nParams x 2 (lo/hi) x nPresets
expRec = zeros(nParams, 2, nPresets);  % expected records
bestControl = cell(nParams, 2);        % which preset ranks #1 (min expRec)

fprintf('Running %d params x 2 perturbations x %d presets = %d campaigns...\n', ...
    nParams, nPresets, nParams*2*nPresets);

for pIdx = 1:nParams
    getter = paramDefs{pIdx,2};
    setter = paramDefs{pIdx,3};
    baseVal = getter(P0);

    for lo_hi = 1:2  % 1=low(0.5x), 2=high(1.5x)
        if lo_hi == 1; mult = 0.5; else; mult = 1.5; end
        newVal = min(1, max(0, baseVal * mult));

        P_pert = setter(P0, newVal);

        erRow = zeros(1, nPresets);
        for pr = 1:nPresets
            rng(P0.seed);
            r = run_campaign('System A', presets{pr}, P_pert, PAX, G);
            er = r.successRate * r.meanRecordsOnSuccess;
            expRec(pIdx, lo_hi, pr) = er;
            erRow(pr) = er;
        end
        [~, bestIdx] = min(erRow);
        bestControl{pIdx, lo_hi} = presets{bestIdx};
        fprintf('  param=%-22s  mult=%.1f  baseVal=%.3f->%.3f  bestControl=%s\n', ...
            paramLabels{pIdx}, mult, baseVal, newVal, bestControl{pIdx,lo_hi});
    end
end

% ---- Print 18-row table ----
fprintf('\n%-24s  %-4s  %-8s  %-8s  %-8s  %-8s  %-8s  %-8s  %-18s\n', ...
    'Parameter','Mult', presets{:}, 'BestControl');
fprintf('%s\n', repmat('-',1,120));
rowNames = {};
for pIdx = 1:nParams
    for lo_hi = 1:2
        if lo_hi == 1; mult = 0.5; else; mult = 1.5; end
        rowData = squeeze(expRec(pIdx, lo_hi, :))';
        fprintf('%-24s  %.1fx  ', paramLabels{pIdx}, mult);
        fprintf('%8.1f  ', rowData);
        fprintf('%-18s\n', bestControl{pIdx,lo_hi});
        rowNames{end+1} = sprintf('%s x%.1f', paramLabels{pIdx}, mult); %#ok<SAGROW>
    end
end

% ---- Tornado chart: segmentation % reduction in expected records ----
% Baseline: none preset, baseline params
rBase = run_campaign('System A', 'none', P0, PAX, G);
baseExpRec = rBase.successRate * rBase.meanRecordsOnSuccess;

segPresetIdx = find(strcmp(presets, 'segmentation_only'));

% For each param perturbation, compute segmentation's % reduction vs none
% tornado shows the RANGE caused by param uncertainty
seg_pct_lo = zeros(nParams, 1);
seg_pct_hi = zeros(nParams, 1);
for pIdx = 1:nParams
    for lo_hi = 1:2
        noneER = expRec(pIdx, lo_hi, 1);       % "none" preset
        segER  = expRec(pIdx, lo_hi, segPresetIdx);
        if noneER > 0
            pctRed = (noneER - segER) / noneER * 100;
        else
            pctRed = 0;
        end
        if lo_hi == 1
            seg_pct_lo(pIdx) = pctRed;
        else
            seg_pct_hi(pIdx) = pctRed;
        end
    end
end

% Sort by range width for tornado
rangeW = abs(seg_pct_hi - seg_pct_lo);
[~, sortIdx] = sort(rangeW, 'descend');

fig11 = figure('Visible','off','Position',[100 100 800 560]);
ax = axes(fig11);
hold(ax,'on');

barWidth = 0.6;
for i = 1:nParams
    pIdx = sortIdx(i);
    lo = min(seg_pct_lo(pIdx), seg_pct_hi(pIdx));
    hi = max(seg_pct_lo(pIdx), seg_pct_hi(pIdx));
    patch(ax, [lo hi hi lo], [i-barWidth/2 i-barWidth/2 i+barWidth/2 i+barWidth/2], ...
          [0.2 0.5 0.8], 'EdgeColor', 'none');
end
% Reference line at baseline
baselinePctRed = 0;
rSeg0 = run_campaign('System A','segmentation_only', P0, PAX, G);
if baseExpRec > 0
    baselinePctRed = (baseExpRec - rSeg0.successRate * rSeg0.meanRecordsOnSuccess) / baseExpRec * 100;
end
xline(ax, baselinePctRed, 'k--', 'LineWidth', 1.5);
text(ax, baselinePctRed, nParams + 0.6, sprintf('Baseline %.1f%%', baselinePctRed), ...
    'HorizontalAlignment','center', 'FontSize', 8);

set(ax, 'YTick', 1:nParams, 'YTickLabel', paramLabels(sortIdx));
xlabel(ax, 'Segmentation % reduction in expected records (vs none preset)');
title(ax, 'Fig 11 – Tornado: Sensitivity of Segmentation Effectiveness');
xlim(ax, [min(seg_pct_lo)-5, max(seg_pct_hi)+5]);
grid(ax, 'on');

drawnow;
exportgraphics(fig11, 'report_figures/Fig11.png', 'Resolution', 300);
fprintf('Saved report_figures/Fig11.png\n');
close(fig11);

% ---- Save ----
save('results/robustness.mat', 'paramLabels', 'presets', ...
     'expRec', 'bestControl', 'seg_pct_lo', 'seg_pct_hi', 'baselinePctRed');

fprintf('=== run_robustness.m complete ===\n\n');

% =========================================================================
%% Local helpers
% =========================================================================
function P = setfield_nested(P, f1, f2, val)
    P.(f1).(f2) = val;
end
