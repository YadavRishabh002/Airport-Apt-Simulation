# MITRE ATT&CK–D3FEND Based Cyber Defence Framework against APT for Airport Infrastructure

**Comparing a centralised biometric database with a DigiYatra-style self-sovereign identity design under the same advanced persistent threat**

Major Project-I (PRJ3908) · Department of Computer Science & Engineering · BML Munjal University, Gurugram · 2026
Team: Rishabh Yadav, Divisha Goel, Isha Arjaria, Ashwika Sharma · Mentor: Dr. Abhishek Jain

---

## Abstract

Airports now hold biometric identity data for millions of passengers on the same networks that attackers already target. This project builds a reproducible MATLAB Monte Carlo framework that measures how much passenger data an airport loses to a multi-step advanced persistent threat (APT), and how much each defence and each identity design changes that loss.

A 98-device airport network and 105,000 synthetic passengers are modelled. An 8-step attack campaign mapped to MITRE ATT&CK is run 1,000 times per scenario against two designs: a centralised biometric database (System A) and a DigiYatra-style self-sovereign identity design (System B). Seven defences, six from MITRE D3FEND and one ATT&CK mitigation, are tested alone and together, and the findings are mapped to NIST CSF 2.0.

Undefended, the campaign succeeds 61.2% of the time, matching the closed-form value of 61.31%. One breach exposes 29,124 records in System A but only 5,300 in System B (81.8% fewer). Network segmentation is the strongest single defence, cutting expected loss by 96.7%, and with all seven defences on no attack succeeds. The conclusions hold under ±50% changes to the assumptions, a network grown to 651 devices, and a re-run with published input figures.

---

## 1. Problem

An airport is a system of systems: check-in, bag drop, e-gates, airline systems and flight databases share one infrastructure used by many organisations. Recent incidents show the risk is real:

- **Seattle-Tacoma Airport, Aug 2024:** Rhysida ransomware disrupted airport IT, including check-in, and data was stolen.
- **Collins Aerospace MUSE, Sep 2025:** ransomware on a shared check-in and boarding platform forced several European airports (Heathrow, Brussels, Berlin, Dublin) onto manual processing.
- **Manchester Airports Group, Aug 2026:** data on about 8.7 million customers was obtained.

At the same time, programmes like India's **DigiYatra** let passengers board by face recognition. In Delhi alone about 57.3 lakh passengers used it from January to November 2025 (about 17,150 a day). A password can be reset; a face cannot.

Public frameworks describe attacks (MITRE ATT&CK), defences (MITRE D3FEND) and organisational outcomes (NIST CSF 2.0), but **none says how much loss a defence prevents for a given airport design**, and no study compares a central database with a DigiYatra-style design under the same attack.

**Research question:** Under the same APT campaign, how much do the identity design and each D3FEND defence change the chance and the size of a passenger-data breach, and what does a flood attack do to the e-gates?

---

## 2. Related work

| Study | What it does | Gap |
|---|---|---|
| Lykou et al., 2019 | Surveyed airport IT staff and analysed attack scenarios on smart-airport assets | No attack simulated or measured |
| Sivakorn et al., 2026 | Reviewed airport incidents and mapped airport risks to MITRE ATT&CK | Qualitative, no numbers |
| Metin et al., 2026 | Airport vulnerabilities 2015–2025 and a governance framework checked with ten experts | Policy level, defences not tested |
| Weinberg, 2024 | Digital twins and synthetic data for testing airport defences | Conceptual, not ATT&CK/D3FEND driven |
| Outkin et al., 2021 | Probability model of multi-step ATT&CK attacks and how defender actions change success | Generic APT3 data, not airports or identity data |
| Mishra & Mukhopadhyay, 2026 | Case study of self-sovereign identity in Indian civil aviation | SSI benefit argued, never measured under attack |
| Ortega del Campo et al., 2017 | Face-spoofing attacks on a face-recognition e-gate at Madrid-Barajas | Camera layer only, not the network or an APT |

**What this project adds:** one ATT&CK campaign run against both a central database and a DigiYatra-style design, with each D3FEND defence measured in records lost.

---

## 3. Objectives

1. **Model the airport:** a 98-device network, 105,000 synthetic passengers and two identity designs.
2. **Simulate the attack:** an 8-step ATT&CK campaign, run 1,000 times per setting.
3. **Measure the defences:** seven controls, alone and together, ranked by records saved.
4. **Measure gate service:** the effect of a flood attack on e-gate queues and passengers.
5. **Test the results:** ±50% changes, bigger networks and published input figures.
6. **Map to NIST CSF 2.0:** turn every finding into an action an airport can take.

---

## 4. Method

### 4.1 Airport network (`build_airport_network.m`)

98 devices and 106 links in 8 zones:

| Zone | Devices |
|---|---|
| Internet (2) | Attacker's C2 server, ISP router |
| DMZ (4) | External firewall, mail relay, web server, internal firewall (INT_FW) |
| Core (2) | Two redundant core switches |
| Terminal (41) | 20 check-in desks, 10 bag drops, 8 kiosks, 3 switches |
| Gates (24) | 5 entry checkpoints, 18 boarding e-gates, 1 switch |
| Admin (14) | 12 staff PCs, helpdesk, admin switch |
| DataCentre (6) | Identity server (IDSRV), two CUPPS servers, AODB, backup, switch |
| Partner (5) | Partner firewall, 4 airline back-end systems |

In the **flat (undefended) network** the admin switch connects straight to the core, so the attacker's shortest path from the phished staff PC to the identity server is **STAFF1 → SW_ADMIN → CORE_A → SW_DC → IDSRV: 4 hops, with no firewall**. With **segmentation** those two shortcut links are removed and the path is forced through INT_FW (5 hops).

### 4.2 Passengers and identity designs (`generate_passengers.m`, `records_in_store.m`)

105,000 synthetic passengers over 21 days (5,000 per day, 40 flights, 4 airlines, 70% using face boarding). ID and phone fields are masked.

| | System A — centralised | System B — DigiYatra-style SSI |
|---|---|---|
| Fields held | Name, government ID, phone, face template (4) | Name, face template (2) |
| Retention | Forever | Deleted 24 h after the flight |
| Records after 21 days | 73,624 (keeps growing) | about 5,300 (saw-tooth) |
| Fake "face matched" gate message | Accepted 90% of the time (unsigned) | Accepted 2% of the time (signed credential) |

### 4.3 Attack campaign (`define_campaign.m`)

Each step can succeed, be detected (which ends the campaign) or fail and be retried, up to 4 attempts. The campaign starts at a random time on day 6.

| Step | ATT&CK technique | Success / detection per attempt | Mean hours |
|---|---|---|---|
| 1 Initial access | T1566.001 Spearphishing Attachment | 0.60 / 0.05 | 12 |
| 2 Persistence | T1078 Valid Accounts | 0.80 / 0.05 | 6 |
| 3 Discovery | T1046 Network Service Discovery | 0.90 / 0.05 | 3 |
| 4 Lateral movement | T1021 Remote Services (per hop) | 0.85 / 0.03 | 4 per hop |
| 5 Collection | T1213 Data from Information Repositories | 0.90 / 0.05 | 4 |
| 6 Exfiltration | T1041 Exfiltration Over C2 Channel | 0.85 / 0.05 | 6 |

Two gate attacks run alongside: **fake "let them through" messages** (T1565.002, 20 attempts) and **flooding the gate server** (T1499).

### 4.4 Defences (`defence_sets.m`)

| Defence | Framework | Counters | Effect in the model |
|---|---|---|---|
| User training | ATT&CK M1017 | T1566.001 | Phishing success × 0.5, detection +0.15 |
| Multi-factor authentication | D3-MFA | T1078 | Stolen-login success → 0.10 |
| Network segmentation | D3-NI | T1021 | Forces the firewall hop: success 0.05, detection 0.50 |
| Honeytokens (decoy records) | D3-DO | T1213 | Detection at collection 0.60 |
| Egress filtering | D3-OTF | T1041 | Exfiltration success × 0.30, detection 0.40 |
| Message authentication | D3-MAN | T1565.002 | Fake gate messages rejected |
| Rate limiting | D3-ITF | T1499 | Each source capped at 2 requests/s |

Network traffic analysis (D3-NTA) is always on and gives the base detection chance.

### 4.5 E-gate service model (`gate_qos.m`)

A second-by-second queue over a 30-minute peak. About one passenger arrives per second and each makes 3 requests to the identity server, which serves 40 requests/s with a 400-request buffer. A passenger who would wait more than 8 s is sent to a manual lane. The flood runs from 600 s to 1,200 s at 600 requests/s from 12 sources.

### 4.6 Monte Carlo engine and verification (`run_campaign.m`, `run_experiment.m`)

- 1,000 campaigns per scenario, 9 defence presets × 2 systems = 18 campaign scenarios, plus 3 gate-service scenarios.
- **Common random numbers (seed 42):** every preset and both systems use the same random numbers, so differences come from the defence, not luck. As a result, attack success and detection are identical for System A and B; the systems differ in how much data a breach exposes.
- **95% confidence interval:** ±1.96·√(p(1−p)/n), which is ±3.0 points at p = 0.612.
- **Closed-form check:** for each step, with q = (1−p_d)(1−p_s) and M = 4 attempts, the step passes with probability (1−p_d)·p_s·(1−q^M)/(1−q). Multiplying all steps (including 4 hops) gives **61.31%**; the simulation gives **61.2%**.
- **Verification:** each module has a `verify_*.m` script with built-in checks; `run_all_checks(true)` runs all of them.

---

## 5. Results

### 5.1 Master results (System A unless stated; 1,000 trials each)

| Preset | Attack success | Detected | Records per breach (A / B) | Expected records lost (A / B) | Fake gate passes (A / B) |
|---|---|---|---|---|---|
| No defence | 61.2% ± 3.0 | 36.9% | 29,124 / 5,300 | 17,824 / 3,243 | 12.35 / 0.28 |
| User training | 33.3% | 57.5% | 29,903 / 5,220 | 9,958 / 1,738 | 6.80 / 0.15 |
| MFA | 21.4% | 27.9% | 30,412 / 5,299 | 6,508 / 1,134 | 4.36 / 0.11 |
| **Segmentation** | **1.9%** | **93.8%** | 30,923 / 5,204 | **588 / 99** | 0.40 / 0.01 |
| Honeytokens | 23.1% | 75.6% | 28,983 / 5,235 | 6,695 / 1,209 | 12.90 / 0.29 |
| Egress filtering | 18.2% | 77.8% | 29,476 / 5,197 | 5,365 / 946 | 12.52 / 0.25 |
| Message authentication | 61.2% | 36.9% | 29,124 / 5,300 | 17,824 / 3,243 | **0.28** / 0.28 |
| Rate limiting | 61.2% | 36.9% | 29,124 / 5,300 | 17,824 / 3,243 | 12.35 / 0.28 |
| **All seven** | **0.0%** | 67.2% | – | **0 / 0** | 0 / 0 |

![Attack success per preset](../report_figures/Fig1.png)

### 5.2 Identity design: SSI cuts how much each breach loses

- A breach exposes **29,124 records** in System A against **5,300** in System B: **81.8% fewer records** and **90.9% fewer data items**.
- Expected loss per attack is 17,824 records in A against 3,243 in B.
- **An undefended System B loses less than System A protected by any single defence except segmentation.** Storing less is itself a defence.

![Records in the identity store over 21 days](../report_figures/Fig5.png)

### 5.3 Ranking the defences: segmentation is the strongest

| Rank | Defence | Cut in expected records (System A) |
|---|---|---|
| 1 | Network segmentation | **96.7%** |
| 2 | Egress filtering | 69.9% |
| 3 | MFA | 63.5% |
| 4 | Honeytokens | 62.4% |
| 5 | User training | 44.1% |

Segmentation works because it forces every attacker through one watched firewall hop. MFA is the only control that *lowers* detection (27.9%), because most attackers fail to log in and give up quietly rather than being caught.

![Ranking of single defences](../report_figures/Fig4.png)

### 5.4 Each defence stops the attack where it was designed to

Share of campaigns ending at each step (System A, %):

| Preset | S1 | S2 | S3 | S4 | S5 | S6 | Success | Detected | Gave up |
|---|---|---|---|---|---|---|---|---|---|
| None | 9.0 | 6.3 | 4.0 | 12.1 | 3.9 | 3.5 | 61.2 | 36.9 | 1.9 |
| Training | **50.0** | 3.1 | 3.6 | 5.4 | 2.2 | 2.4 | 33.3 | 57.5 | 9.2 |
| MFA | 9.4 | **61.1** | 2.0 | 3.3 | 1.4 | 1.4 | 21.4 | 27.9 | 50.7 |
| Segmentation | 9.3 | 6.3 | 4.9 | **77.3** | 0.1 | 0.2 | 1.9 | 93.8 | 4.3 |
| Honeytokens | 8.7 | 4.3 | 4.4 | 11.1 | **47.1** | 1.3 | 23.1 | 75.6 | 1.3 |
| Egress | 9.0 | 5.8 | 5.4 | 10.4 | 3.1 | **48.1** | 18.2 | 77.8 | 4.0 |
| All seven | 52.3 | 32.4 | 0.9 | 13.9 | 0.4 | 0.1 | 0.0 | 67.2 | 32.8 |

![Where each defence stops the campaign](../report_figures/Fig12.png)

### 5.5 E-gates

- **Fake gate messages:** without signing, System A accepts 12.35 of 20 fake "face matched" messages. Message authentication cuts this to 0.28 (97.7% fewer). System B stays at or below 0.29 in every preset because its credentials are signed.
- **Flood (denial of service):** with no defence, the queue fills (360 of 400), latency reaches 9 s and **579 of 1,782 passengers (32.5%)** are sent to manual lanes. With rate limiting at 2 requests/s per source, **no passenger is diverted**.
- **Breaking point:** rate limiting holds up to **18 attacking machines** (18 × 2 + 3 normal = 39 ≤ 40 requests/s) and fails from **19** (41 > 40): 11.2% diverted at 19, 26.5% at 20, 32.2% at 30.

![E-gate throughput under a flood](../report_figures/Fig6.png)
![Rate-limit breaking point](../report_figures/Fig9.png)

### 5.6 Deletion window decides the SSI benefit

| Data kept after flight | 6 h | 12 h | **24 h** | 48 h | 72 h | 1 week |
|---|---|---|---|---|---|---|
| System B advantage over A | 90.8% | 88.0% | **81.8%** | 69.8% | 57.7% | 10.2% |

If an airport keeps credentials for three days or more, most of the SSI benefit is lost. The deletion policy matters as much as the technology.

![Deletion window](../report_figures/Fig8.png)

---

## 6. Robustness

- **±50% on assumptions:** nine assumed parameters were each set to 0.5× and 1.5× (18 cases). Segmentation ranked first in all 18, cutting expected records by 93.6%–98.1%. Even a firewall that detects nobody still gives 83.2%, more than any other single defence. ([Fig 11](../report_figures/Fig11.png))
- **Bigger network:** growing the airport from 98 to 651 devices leaves the attack path at 4 hops (5 segmented) and success unchanged; only a choke point helps. ([Fig 10](../report_figures/Fig10.png))
- **Published inputs (`run_realdata.m`):** six assumptions were replaced with published figures — phishing rates (KnowBe4 2025), the MFA effect (Microsoft study, 2023), detection rate and attack duration (Mandiant M-Trends 2025), and DigiYatra volume at Delhi (Government reply in Parliament, Jan–Nov 2025).

| Defence | Cut, assumed inputs | Cut, published inputs |
|---|---|---|
| Segmentation | 96.7% | **97.0%** |
| MFA | 63.5% | 96.8% |
| Egress filtering | 69.9% | 72.9% |
| Honeytokens | 62.4% | 69.7% |
| User training | 44.1% | 51.6% |
| All seven | 100% | 100% |

Segmentation stays first; MFA rises to an effective tie because the published MFA effect is far stronger than assumed. Undefended success falls from 61.2% to 41.2% because fewer real staff click phishing e-mails. Segmentation, honeytokens and egress filtering keep their assumed effects because no public measurement of them was found.

---

## 7. What an airport should do (NIST CSF 2.0)

| Function | Action | Evidence |
|---|---|---|
| **Govern** | Set a retention limit of 24 hours or less for biometric credentials | SSI advantage falls from 81.8% (24 h) to 10.2% (1 week) |
| **Identify** | Treat the identity server and the admin-to-core links as crown jewels | Undefended path reaches IDSRV in 4 hops with no firewall |
| **Protect** | Segment first; then egress filtering, MFA and training; use signed SSI credentials | Segmentation −96.7%; signed messages −97.7% fake passes |
| **Detect** | Seed honeytokens and watch the firewall between zones | Honeytokens detect 75.6%; segmentation detects 93.8% |
| **Respond** | Rate-limit each source and plan for floods larger than 18 machines | Rate limiting breaks at 19 sources |
| **Recover** | Keep manual lanes ready; store less data so breaches are smaller | 32.5% diverted under an unmitigated flood |

---

## 8. Conclusion

- **Defences cut how often a breach happens.** Network segmentation alone cuts expected loss by 96.7% and was the best single defence in every test; with all seven defences layered, 0 of 1,000 attacks succeeded.
- **The identity design cuts how much each breach loses.** A DigiYatra-style design loses 81.8% fewer records, but only if data is deleted within a day.

### Limitations

- Probabilities and times are engineering assumptions, tested but not measured at a real airport.
- Passengers are synthetic; attacks are shorter than real-world dwell times.
- Success and detection are identical for A and B by design (common random numbers).
- The flood uses a fixed 12-source attack; real attackers rotate sources and adapt.
- Phone-side SSI risks (malware, SIM swap) and GPS spoofing are not modelled.

### Future work

- Calibrate the model with airport penetration-test data.
- Add phone malware, SIM swap and GPS spoofing.
- Rank defences by risk reduced per rupee to guide budget choices.

---

## Live demonstration

`demo_dashboard` lets you tick any combination of the seven defences and see success, detection, where attacks stop and records lost in System A and B. `demo_attack_live` replays one real trial from the 1,000-trial run on the network map, step by step.

![Dashboard, all defences](../report_figures/Demo_dashboard_1111111.png)
![Replay: undefended attack](../report_figures/Demo_attack_none_success.png)
![Replay: attacker caught at the firewall](../report_figures/Demo_attack_segmentation_only_detected.png)

---

## References

1. MITRE, *ATT&CK Enterprise Matrix*. https://attack.mitre.org/matrices/enterprise/
2. MITRE, *D3FEND: A knowledge graph of cybersecurity countermeasures*. https://d3fend.mitre.org/
3. MITRE, *ATT&CK Mitigation M1017: User Training*. https://attack.mitre.org/mitigations/M1017/
4. NIST, *The NIST Cybersecurity Framework (CSF) 2.0*, CSWP 29, Feb. 2024, doi:10.6028/NIST.CSWP.29.
5. IATA, *Common Use Passenger Processing Systems (CUPPS)*. https://www.iata.org/en/publications/manuals/iata-common-use-passenger-processing-systems-cupps/
6. J. Kutscher, *M-Trends 2025*, Mandiant / Google Cloud, Apr. 2025. https://cloud.google.com/blog/topics/threat-intelligence/m-trends-2025/
7. G. Lykou, A. Anagnostopoulou, D. Gritzalis, "Smart airport cybersecurity: Threat mitigation and cyber resilience controls," *Sensors*, 19(1), 2019, doi:10.3390/s19010019.
8. B. Metin, H. B. Dümer, M. Wynn, "Aviation cybersecurity governance: Towards an operational framework and solutions agenda for the airport domain," *Information*, 17(2), 2026, doi:10.3390/info17020177.
9. S. Sivakorn et al., "Safeguarding skies: Airport cybersecurity in the digital age," arXiv:2604.23545, 2026.
10. A. I. Weinberg, "The role and applications of airport digital twin in cyberattack protection during the generative AI era," arXiv:2408.05248, 2024.
11. A. V. Outkin et al., "Defender policy evaluation and resource allocation using MITRE ATT&CK evaluations data," Sandia National Laboratories, SAND2021-7713, 2021. https://www.osti.gov/biblio/1821969
12. A. S. S. Mishra, A. Mukhopadhyay, "Decentralizing trust: Self-sovereign identity implementation in India's civil aviation ecosystem," AMCIS 2026.
13. J. Ortega del Campo et al., presentation-attack testing of a face-recognition e-gate pilot at Madrid-Barajas airport, 2017.
14. Port of Seattle, *Port cyberattack archive*. https://www.portseattle.org/news/port-cyberattack-archive
15. Computer Weekly, "Cyber attack that downed airport systems confirmed as ransomware," Sep. 2025.
16. Help Net Security, "Manchester Airports Group breached, millions of customers' data stolen," Aug. 2026.
17. Digi Yatra Foundation, *Digi Yatra Privacy Policy*. https://digiyatrafoundation.com/
