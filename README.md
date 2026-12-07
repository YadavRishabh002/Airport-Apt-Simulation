# Airport APT Simulation — MITRE ATT&CK / D3FEND Cyber-Defence Framework

**How much passenger identity data does an airport lose to an advanced persistent threat (APT) — and which defences and identity designs actually reduce that loss?**

This repository contains a complete MATLAB Monte Carlo simulation that answers that question for a model airport. It compares two passenger-identity designs under the same multi-step attack:

- **System A — centralised biometric database:** every passenger's name, government ID, phone number and face template are kept permanently on one identity server.
- **System B — DigiYatra-style self-sovereign identity (SSI):** only name and face template reach the airport, signed by the passenger's device, and they are deleted 24 hours after the flight.

The attack is an 8-step campaign mapped to **MITRE ATT&CK**. Seven defences — six from **MITRE D3FEND** and one ATT&CK mitigation — are switched on alone and together, and every finding is mapped to the **NIST Cybersecurity Framework 2.0**.

📄 **Full write-up:** [`docs/PROJECT_REPORT.md`](docs/PROJECT_REPORT.md)

![Airport network and attack paths](report_figures/Fig4_2_network_paths.png)

---

## Key results (1,000 simulated attacks per scenario)

| | Result |
|---|---|
| Undefended attack success | **61.2%** (closed-form check: 61.31%) |
| Records lost per breach | System A **29,124** vs System B **5,300** → **81.8% fewer** with SSI |
| Best single defence | **Network segmentation** — attack success 61.2% → 1.9%, expected loss cut by **96.7%** |
| All seven defences together | **0 of 1,000** attacks succeed |
| Fake e-gate passes (of 20) | 12.35 → **0.28** with signed messages; System B ≤ 0.29 always |
| E-gate flood (DoS) | 32.5% of passengers pushed to manual lanes → **0%** with rate limiting (holds up to 18 attacking machines, breaks at 19) |
| Deletion window | SSI advantage is 81.8% at 24 h but only **10.2%** at one week |

The ranking holds when every assumed probability is moved ±50% (segmentation first in all 18 cases) and when six assumptions are replaced with published figures (segmentation still first at 97.0%).

---

## Requirements

- **MATLAB R2022b or later** (tested on MATLAB Online)
- **No toolboxes** — base MATLAB only
- Set MATLAB to the **Light** theme before exporting figures

## Quick start

Clone the repo, open the folder in MATLAB and run:

```matlab
% Verify every module and reproduce the main experiment + Fig1–Fig7 (~75 s)
run_all_checks(true)

% Live demos
demo_dashboard                                    % tick defences, see results update
demo_attack_live                                  % replay one successful undefended attack
demo_attack_live("segmentation_only","detected")  % attacker caught at the internal firewall
demo_attack_live("mfa_only","gaveup")             % attacker gives up at the stolen-login step
```

### Reproduce everything

```matlab
run_all_checks(true)   % unit checks + run_experiment + Fig1–Fig7
run_sensitivity        % deletion-window and flood-size sweeps (Fig8, Fig9)
run_scaling            % network 98 → 651 devices (Fig10)
run_robustness         % ±50% on nine assumptions (Fig11)
run_stopstep           % where each defence stops the attack (Fig12)
run_realdata           % re-run with six published inputs
make_network_figure    % network + attack-path figure
print_report_numbers   % prints every number quoted in the report
```

Saved results are in `results/`, so `make_plots` and `replot_figures` can redraw figures without re-running the simulation.

---

## Repository structure

```text
config_params.m           Every assumed number in one place (seed 42)
build_airport_network.m   98-device, 106-link airport network in 8 zones
generate_passengers.m     105,000 synthetic passengers over 21 days
define_campaign.m         8-step MITRE ATT&CK campaign and its D3FEND counters
records_in_store.m        Records held by System A / System B at any hour
attack_path.m             Shortest route from the foothold to the identity server (flat or segmented)
attempt_step.m            One attack step with retries: success, detection or give-up
run_campaign.m            Monte Carlo runner (1,000 campaigns)
gate_qos.m                Second-by-second e-gate queue under a flood attack
defence_sets.m            Seven defence switches, nine presets
run_experiment.m          Runs all scenarios and writes results/
make_plots.m              Main figures Fig1–Fig7

run_sensitivity.m  run_scaling.m  run_robustness.m  run_stopstep.m  run_realdata.m
                          Robustness and extra analyses (Fig8–Fig12, realdata.csv)
replot_figures.m          Redraw Fig10–Fig11 from saved data
make_network_figure.m     Network and attack-path figure
print_report_numbers.m    Print every reported number from saved results
demo_dashboard.m          Interactive defence dashboard
demo_attack_live.m        Animated replay of one attack on the network

verify_*.m                One verification script per module (run by run_all_checks.m)

results/                  Saved results (.mat) and tables (.csv)
report_figures/           All figures (Fig1–Fig12, network figure, demo screenshots)
docs/PROJECT_REPORT.md    Full project report
```

---

## Important note on the data

- **All passenger data is synthetic.** No real personal, booking or biometric data is used. ID and phone fields are masked (`XXXX…`).
- **All probabilities and times are engineering assumptions** set in `config_params.m`. Results are relative comparisons under stated assumptions, not measured breach rates for any real airport.
- DigiYatra is modelled only from its public design principles (data minimisation, 24-hour deletion, signed credentials), not from its source code or production data.
- This is a **defensive** simulation. It attacks no real system.

---

## Team

Major Project-I (PRJ3908), Department of Computer Science & Engineering, School of Engineering and Technology, **BML Munjal University**, Gurugram (2026)

- Rishabh Yadav
- Divisha Goel
- Isha Arjaria
- Ashwika Sharma

**Mentor:** Dr. Abhishek Jain
