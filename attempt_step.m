function [success, detected, totalHours, attempts] = attempt_step(pSuccess, pDetect, meanHours, maxRetries)
%ATTEMPT_STEP  Simulates one APT attack step with persistence, retries, and timing.
%
%   [success, detected, totalHours, attempts] = attempt_step(pSuccess, pDetect, meanHours, maxRetries)
%
%   Inputs:
%       pSuccess   - Per-attempt probability of success (0 <= pSuccess <= 1)
%       pDetect    - Per-attempt probability of detection (0 <= pDetect <= 1)
%       meanHours  - Mean duration in hours per attempt (exponential distribution)
%       maxRetries - Maximum retries allowed after initial attempt (default: P.maxRetries)
%
%   Outputs:
%       success    - True if the step succeeded without being detected
%       detected   - True if the attacker was detected during any attempt
%       totalHours - Total elapsed time in hours spent across all attempts
%       attempts   - Total number of attempts executed (1 <= attempts <= 1 + maxRetries)
%
%   Logic & Execution Sequence (Base MATLAB only - no toolboxes):
%       Total attempts possible = 1 + maxRetries.
%       For each attempt k = 1 .. (1 + maxRetries):
%         1. Duration drawn from Exponential(meanHours):
%            T_k = -meanHours * log(rand())   [inverse transform sampling]
%            totalHours accumulates T_k.
%         2. Detection check:
%            If rand() < pDetect:
%              The attacker is caught!
%              detected = true; success = false; stop immediately.
%         3. Success check (if not detected):
%            If rand() < pSuccess:
%              The attempt succeeds!
%              success = true; detected = false; stop immediately.
%         4. If failed and not detected:
%            Proceed to attempt k + 1 if k <= maxRetries.
%            If all retries exhausted without detection:
%              give up (success = false; detected = false).

%% 1. Default Parameters
if nargin < 4 || isempty(maxRetries)
    P = config_params();
    maxRetries = P.maxRetries;
end
if nargin < 3 || isempty(meanHours)
    meanHours = 1.0;
end
if nargin < 2 || isempty(pDetect)
    pDetect = 0.05;
end
if nargin < 1 || isempty(pSuccess)
    pSuccess = 0.50;
end

%% 2. Execution Loop
maxAttempts = 1 + maxRetries;
totalHours  = 0.0;
success     = false;
detected    = false;
attempts    = 0;

for k = 1:maxAttempts
    attempts = k;
    
    % Exponential duration via base MATLAB inverse transform sampling
    % Guard against rand() returning exactly 0 by using (1 - rand())
    dt = -meanHours * log(1.0 - rand());
    totalHours = totalHours + dt;
    
    % Detection check occurs first per attempt
    if rand() < pDetect
        detected = true;
        success  = false;
        return;
    end
    
    % Success check evaluated only if not detected
    if rand() < pSuccess
        success  = true;
        detected = false;
        return;
    end
    
    % If both false: attempt failed cleanly; loop continues to next retry
end

% If loop finishes without detection or success: all retries exhausted (give up)
success  = false;
detected = false;

end
