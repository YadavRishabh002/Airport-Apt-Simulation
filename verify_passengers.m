%% verify_passengers.m
%  Run AFTER uploading config_params.m and generate_passengers.m to your
%  MATLAB Drive folder (PRJ-Cyber/).
%
%  HOW TO RUN ON MATLAB ONLINE:
%    1. Upload generate_passengers.m to PRJ-Cyber/ (same folder as config_params.m)
%    2. Open verify_passengers.m and press Run, OR type:
%           verify_passengers
%       in the Command Window.
%    3. MATLAB will print a summary and open two figures.

clear; clc;

%% ---- Load config and generate passengers ----
P   = config_params();
PAX = generate_passengers(P);

%% ---- Print first 8 rows ----
fprintf('\n--- First 8 passenger rows ---\n');
disp(PAX(1:8, :));

%% ---- Print last 5 rows (should be near end of day 21) ----
fprintf('--- Last 5 passenger rows ---\n');
disp(PAX(end-4:end, :));

%% ---- Column-level checks ----
fprintf('--- Checks ---\n');

% 1. Correct total
assert(height(PAX) == P.nDays * P.paxPerDay, 'Wrong row count');
fprintf('  Row count      : %d  OK\n', height(PAX));

% 2. No real data – GovtID must start with XXXX
assert(all(startsWith(PAX.GovtID, 'XXXX')), 'GovtID not masked!');
fprintf('  GovtID masking : OK (all start with XXXX)\n');

% 3. No real data – Phone must start with XXXXX
assert(all(startsWith(PAX.Phone, 'XXXXX')), 'Phone not masked!');
fprintf('  Phone masking  : OK (all start with XXXXX)\n');

% 4. PNR is 6 characters
assert(all(strlength(PAX.PNR) == 6), 'PNR not 6 chars');
fprintf('  PNR length     : OK (all 6 chars)\n');

% 5. CredArrHour is always BEFORE DepartHour
assert(all(PAX.CredArrHour <= PAX.DepartHour), ...
    'Some credentials arrive after departure!');
fprintf('  Credential timing: OK (always before departure)\n');

% 6. Biometric share is close to target (within ±2%)
bioRate = mean(PAX.UseBiometric);
assert(abs(bioRate - P.bioShare) < 0.02, ...
    'Biometric rate %.2f far from target %.2f', bioRate, P.bioShare);
fprintf('  Biometric rate : %.2f%%  (target %.0f%%)  OK\n', ...
        100*bioRate, 100*P.bioShare);

% 7. TemplateHash present for biometric users, N/A for others
bioRows    = PAX.UseBiometric;
assert(all(startsWith(PAX.TemplateHash(bioRows),  'BIO_')), ...
    'Missing BIO_ hash for biometric passenger');
assert(all(PAX.TemplateHash(~bioRows) == "N/A"), ...
    'Non-biometric passenger has a hash');
fprintf('  TemplateHash   : OK (BIO_ for biometric, N/A otherwise)\n');

%% ---- Figure 1: Passenger departure times over simulation ----
fig1 = figure('Name','Passenger Departures','NumberTitle','off');
histogram(PAX.DepartHour, 100, 'FaceColor',[0.2 0.5 0.9]);
xlabel('Simulation hour');
ylabel('Passengers');
title('Synthetic passenger departure distribution (21 days)');
xline(24,  '--k', 'Day 2');
xline(120, '--r', 'Day 6 (attack window)','LabelVerticalAlignment','bottom');
xline(144, '--r', 'Day 7');
grid on;

%% ---- Figure 2: Airline share pie ----
fig2 = figure('Name','Airline Share','NumberTitle','off');
al_counts = groupcounts(PAX, 'Airline');
pie(al_counts.GroupCount, al_counts.Airline);
title('Passenger share by airline (synthetic)');

fprintf('\nAll checks passed.  Module 3 is working correctly.\n');

%% ---- Save Figures to "figures" Folder ----
if ~exist('figures', 'dir')
    mkdir('figures');
end
drawnow;
exportgraphics(fig1, fullfile('figures', 'verify_passengers_departures.png'), 'Resolution', 300);
exportgraphics(fig2, fullfile('figures', 'verify_passengers_airline_share.png'), 'Resolution', 300);
