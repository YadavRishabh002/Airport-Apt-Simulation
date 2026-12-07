function PAX = generate_passengers(P)
%GENERATE_PASSENGERS  Create a table of synthetic passenger records.
%
%   PAX = generate_passengers(P)
%
%   INPUT
%     P  – struct returned by config_params()
%
%   OUTPUT
%     PAX – MATLAB table, one row per passenger, with columns:
%             PaxID        | string   | unique ID, e.g. "PAX_000001"
%             Name         | string   | SYNTHETIC random name, NOT real
%             GovtID       | string   | masked, e.g. "XXXX4821"
%             Phone        | string   | masked, e.g. "XXXXX67043"
%             PNR          | string   | 6-char alphanumeric booking ref
%             Flight       | string   | e.g. "AL2_F07"
%             Airline      | string   | "AL1" .. "AL4"
%             DepartHour   | double   | hours since sim start (day 1 = 0h)
%             CredArrHour  | double   | when credential reaches airport
%             UseBiometric | logical  | true if passenger uses face boarding
%             TemplateHash | string   | synthetic SHA-like hash (fake)
%
%   IMPORTANT: ALL DATA IS SYNTHETIC.
%     - Names are random combinations; no real person is represented.
%     - GovtID and Phone are masked with 'X'; the shown digits are random.
%     - TemplateHash is a random hex string; it is NOT a real biometric.
%
%   USAGE:
%     P   = config_params();
%     PAX = generate_passengers(P);
%     disp(head(PAX, 5))          % first 5 rows
%     summary(PAX)                % column types and ranges
%
%   See also: config_params, build_airport_network

% =========================================================================
%% 0.  Seed the random number generator for reproducibility
% =========================================================================
rng(P.seed);   % P.seed = 42 from config_params – same seed = same table

% =========================================================================
%% 1.  Derived counts  (all from config_params – no magic numbers here)
% =========================================================================
nTotal = P.nDays * P.paxPerDay;    % total passenger records
nAL    = P.nAirlines;              % 4 airlines

% Number of flights across the whole simulation period
nFlightsTotal = P.nDays * P.flightsPerDay;   % 21 * 40 = 840

fprintf('Generating %d synthetic passengers over %d days...\n', ...
        nTotal, P.nDays);

% =========================================================================
%% 2.  SYNTHETIC NAME POOL
%      26 made-up first names and 26 made-up last names.
%      These look plausible but are NOT real people.
%      We pick one of each at random for every passenger.
% =========================================================================
firstPool = ["Arav","Bini","Ceda","Dovi","Elan","Fira","Gole","Hemi", ...
             "Isel","Jovi","Kamu","Leva","Miro","Navi","Orin","Pelu", ...
             "Qira","Reno","Siva","Toma","Uzel","Vori","Wamu","Xela", ...
             "Yona","Zuri"];

lastPool  = ["Aryan","Barov","Chelm","Dovan","Enkir","Faroo","Govil", ...
             "Hulim","Ikram","Jovir","Kelav","Luran","Moran","Nuliv", ...
             "Oviru","Perav","Qelan","Rovir","Sarun","Telar","Urvij", ...
             "Virun","Wolin","Xeriv","Yolun","Zavir"];

% Draw random indices (with replacement – many passengers share first names,
% just as in real life)
fi = randi(numel(firstPool), nTotal, 1);   % first-name index per passenger
li = randi(numel(lastPool),  nTotal, 1);   % last-name index per passenger
Name = firstPool(fi)' + " " + lastPool(li)';   % "Arav Barov" style strings

% =========================================================================
%% 3.  PaxID  –  PAX_000001 … PAX_105000
% =========================================================================
ids   = (1:nTotal)';
% Zero-pad to 6 digits: arrayfun returns a cell of chars, string() converts it
PaxID = string(arrayfun(@(n) sprintf('PAX_%06d', n), ids, 'UniformOutput', false));

% =========================================================================
%% 4.  MASKED GovtID and Phone
%      Real fields are replaced with 'X'; only the last digits are random.
%      Format:  GovtID = "XXXX####"  (4 visible random digits)
%               Phone  = "XXXXX#####" (5 visible random digits)
%      This ensures NO real identity information is stored.
% =========================================================================
govtSuffix  = randi(9999,  nTotal, 1);
phoneSuffix = randi(99999, nTotal, 1);

% Build masked strings using sprintf into a cell, then convert to string array
GovtID = string(arrayfun(@(n) sprintf('XXXX%04d', n), govtSuffix,  'UniformOutput', false));
Phone  = string(arrayfun(@(n) sprintf('XXXXX%05d', n), phoneSuffix, 'UniformOutput', false));

% =========================================================================
%% 5.  PNR  –  6-character alphanumeric booking reference  (synthetic)
% =========================================================================
alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';  % 32 chars (no 0,O,1,I)
pnrIdx   = randi(numel(alphabet), nTotal, 6);   % 6 chars per passenger
PNR      = string(cellstr(alphabet(pnrIdx)));   % convert to string array

% =========================================================================
%% 6.  Flight and Airline assignment
%      Each day has P.flightsPerDay (40) flights, spread across P.nAirlines
%      airlines. Flights are numbered per-airline per-day.
%      Passengers are assigned to a flight uniformly at random.
% =========================================================================

% Build a list of all flight IDs (e.g. "AL2_F07_D03" = airline 2, flight 7, day 3)
% We'll store shorter labels: "AL2_F07" and track the day via DepartHour.

flightPerAL = P.flightsPerDay / nAL;   % 10 flights per airline per day

% Assign each passenger a random flight index (1 .. nFlightsTotal)
flightIdx = randi(nFlightsTotal, nTotal, 1);

% Map flight index to day, airline, flight number within airline
dayOfFlight     = floor((flightIdx - 1) / P.flightsPerDay);       % 0-based
withinDayIdx    = mod(flightIdx - 1, P.flightsPerDay);             % 0-based
airlineIdx      = floor(withinDayIdx / flightPerAL) + 1;           % 1..nAL
flightNumInAL   = mod(withinDayIdx,  flightPerAL)   + 1;           % 1..10

Airline = "AL" + string(airlineIdx);
% Build flight label: e.g. "AL2_F07" — use sprintf for zero-padded number
Flight  = string(arrayfun(@(a,f) sprintf('AL%d_F%02d', a, f), ...
                           airlineIdx, flightNumInAL, 'UniformOutput', false));

% =========================================================================
%% 7.  Departure Hour
%      Flights are spread across a 16-hour operating day (06:00–22:00).
%      Hour 0 in the simulation = midnight at start of Day 1.
%      Departure = day * 24 + 6 + random offset within 16 h.
% =========================================================================
% Each passenger's departure is their flight's scheduled departure.
% For simplicity, every unique flight gets a fixed random departure time
% within the operating day.

operatingHours = 16;   % 6 AM to 10 PM
% One departure offset per flight-within-day slot (40 slots)
flightDepartOffset = sort(operatingHours * rand(P.flightsPerDay, 1));

withinDayDep = flightDepartOffset(withinDayIdx + 1);   % each pax's slot offset
DepartHour   = dayOfFlight * 24 + 6 + withinDayDep;   % absolute sim hour

% =========================================================================
%% 8.  Credential Arrival Hour  (when credential reaches airport)
%      System A: a credential may arrive up to P.shareLeadHours before dep.
%      System B: same arrival, but purge happens after dep (see module 5).
%      We model: CredArrHour = DepartHour - Uniform(0, shareLeadHours)
% =========================================================================
leadTime    = P.shareLeadHours * rand(nTotal, 1);   % 0–24 h before departure
CredArrHour = DepartHour - leadTime;

% =========================================================================
%% 9.  Biometric flag
%      Bernoulli draw: each passenger uses face boarding with prob P.bioShare
% =========================================================================
UseBiometric = rand(nTotal, 1) < P.bioShare;   % logical column

% =========================================================================
%% 10. Synthetic TemplateHash
%      Only generated for biometric passengers (others get "N/A").
%      Format: "BIO_" followed by 16 random hex characters.
%      This is NOT a real biometric; it's a placeholder identifier.
% =========================================================================
hexChars   = '0123456789abcdef';
hashIdx    = randi(16, nTotal, 16);             % 16 hex digits per passenger
hashStrs   = string(cellstr(hexChars(hashIdx)));% convert to strings

TemplateHash = repmat("N/A", nTotal, 1);        % default: not biometric
TemplateHash(UseBiometric) = "BIO_" + hashStrs(UseBiometric);

% =========================================================================
%% 11. Assemble the table
% =========================================================================
PAX = table( ...
    PaxID, ...
    Name, ...
    GovtID, ...
    Phone, ...
    PNR, ...
    Flight, ...
    Airline, ...
    DepartHour, ...
    CredArrHour, ...
    UseBiometric, ...
    TemplateHash);

% =========================================================================
%% 12. Quick validation
% =========================================================================
assert(height(PAX) == nTotal, ...
    'Row count mismatch: expected %d, got %d.', nTotal, height(PAX));

bioCount = sum(PAX.UseBiometric);
fprintf('Done.  %d total passengers.\n', height(PAX));
fprintf('  Biometric users : %d  (%.1f%% – target %.0f%%)\n', ...
        bioCount, 100*bioCount/nTotal, 100*P.bioShare);
fprintf('  Flight spread   : %.1f to %.1f simulation-hours\n', ...
        min(PAX.DepartHour), max(PAX.DepartHour));
fprintf('  Airlines        : %s\n', ...
        strjoin(unique(PAX.Airline)', ', '));

end  % function
