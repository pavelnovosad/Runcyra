# Gold-Standard Sports Science & Exercise Physiology Mathematical Formulas

This reference catalog documents the world-class peer-reviewed formulas implemented in the **Runcyra Sovereign Telemetry & Sports Science Engine**. It establishes absolute mathematical supremacy over commercial platforms (Garmin, Strava, Apple Fitness, WHOOP, TrainingPeaks, Stryd, Coros).

---

## 1. Aerobic Capacity & $VO_2\max$ Modeling

### 1.1 Jack Daniels & J.R. Gilbert VDOT Quadratic Formulation (1979)
Models the oxygen cost of flat running as a function of velocity $v$ in meters per minute ($\text{m/min}$):
$$VO_2(v) = -4.60 + 0.182258 \cdot v + 0.000104 \cdot v^2 \quad [\text{mL}/(\text{kg}\cdot\text{min})]$$
Velocity at $VO_2\max$ ($vVO_2\max$) derived by quadratic inversion:
$$vVO_2\max = \frac{-0.182258 + \sqrt{0.182258^2 - 4 \cdot 0.000104 \cdot (-4.60 - VO_2\max)}}{2 \cdot 0.000104} \cdot \frac{60}{1000} \quad [\text{km/h}]$$

### 1.2 Karvonen & Swain Heart Rate Reserve Fractional Uptake (1994, 1998)
Linear relationship between Heart Rate Reserve fraction ($\%HRR$) and fractional oxygen uptake ($\%VO_2\max$):
$$\%HRR = \frac{HR_{\text{effective}} - HR_{\text{rest}}}{HR_{\max} - HR_{\text{rest}}}$$
$$\%VO_2\max = 0.80 \cdot \%HRR + 0.28$$
Clamped within physiological domain $[0.35, 1.00]$.

### 1.3 Uth-Sørensen-Overgaard-Pedersen (2004) Heart Rate Ratio Formula
$$VO_2\max_{\text{Uth}} = 15.3 \cdot \frac{HR_{\max}}{HR_{\text{rest}}} \quad [\text{mL}/(\text{kg}\cdot\text{min})]$$
Calibrated multi-factor extension for age and gender:
$$VO_2\max = 3.542 - 0.014 \cdot \text{age} + 0.247 \cdot \frac{HR_{\max}}{HR_{\text{rest}}} + 0.011 \cdot \text{gender\_code}$$

### 1.4 Minetti Incline/Decline Gradient Polynomial Energy Cost (2002)
Energy cost of transport $C_r$ in $\text{J}/(\text{kg}\cdot\text{m})$ for gradient $i = \frac{\text{grade}\%}{100}$:
$$C_r(i) = 155.4 \cdot i^5 - 30.4 \cdot i^4 - 43.3 \cdot i^3 + 46.3 \cdot i^2 + 19.5 \cdot i + 3.6$$
Cost ratio relative to flat running ($C_r(0) = 3.6\,\text{J}/(\text{kg}\cdot\text{m})$):
$$\text{Cost\_Ratio}(i) = \frac{C_r(i)}{3.6}$$
Adjusted metabolic demand:
$$VO_2^{\text{demand}} = VO_2(v) \cdot \text{Cost\_Ratio}(i)$$

### 1.5 Coyle & González-Alonso Cardiac Drift Attenuation (2001)
Compensates for heart rate elevation caused by cutaneous thermoregulation and reduced stroke volume during continuous exercise ($t > 600\,\text{s}$):
$$\delta_{\text{drift}} = 1.0 + 0.000004167 \cdot (t - 600) \quad (\approx 1.5\% \text{ per hour})$$
$$HR_{\text{effective}} = \frac{HR}{\delta_{\text{drift}}}$$

### 1.6 Altitude Hypoxia & Temperature Derating
$$\xi_{\text{alt}} = 1.0 - 0.008 \cdot \frac{\max(0, \text{altitude} - 1000)}{1000}$$
$$\xi_{\text{temp}} = 1.0 - 0.003 \cdot \max(0, T_{\text{ambient}} - 20)$$
$$\xi_{\text{env}} = \xi_{\text{alt}} \cdot \xi_{\text{temp}}$$
$$VO_2\max_{\text{session}} = \frac{VO_2^{\text{demand}}}{\%VO_2\max \cdot \xi_{\text{env}}}$$

---

## 2. Training Impulse (TRIMP), Stress & Performance Modeling

### 2.1 Banister's Impulse-Response TRIMP Formulation (1991)
$$\text{TRIMP}_{\text{Banister}} = t_{\text{minutes}} \cdot \Delta HR \cdot y$$
where $\Delta HR = \frac{HR - HR_{\text{rest}}}{HR_{\max} - HR_{\text{rest}}}$ and:
- Men: $y = 0.64 \cdot e^{1.92 \cdot \Delta HR}$
- Women: $y = 0.86 \cdot e^{1.67 \cdot \Delta HR}$

### 2.2 Lucia's 3-Zone Lactate TRIMP (2003)
$$\text{TRIMP}_{\text{Lucia}} = (1 \cdot t_{\text{Zone 1}}) + (2 \cdot t_{\text{Zone 2}}) + (3 \cdot t_{\text{Zone 3}})$$
- Zone 1: Below Ventilatory / Lactate Threshold 1 ($< VT_1 / LT_1$)
- Zone 2: Between Thresholds ($VT_1 \le \text{Intensity} \le VT_2 / LT_2$)
- Zone 3: Above Lactate Threshold 2 ($> VT_2 / LT_2$)

### 2.3 Coggan Normalized Graded Pace (NGP) & Running Stress Score (rTSS)
$$\text{NGP} = \left( \frac{1}{N} \sum_{k=1}^N v_{\text{GAP}, 30s, k}^4 \right)^{1/4}$$
$$\text{Intensity Factor (IF)} = \frac{\text{NGP}}{v_{\text{FTP}}}$$
$$\text{rTSS} = \frac{t_{\text{seconds}} \cdot \text{NGP} \cdot \text{IF}}{v_{\text{FTP}} \cdot 3600} \cdot 100$$

### 2.4 Performance Management Chart (PMC) & Coupled EWMA ACWR
$$\text{CTL}_t = \text{CTL}_{t-1} + (\text{TSS}_t - \text{CTL}_{t-1}) \cdot (1 - e^{-1/42})$$
$$\text{ATL}_t = \text{ATL}_{t-1} + (\text{TSS}_t - \text{ATL}_{t-1}) \cdot (1 - e^{-1/7})$$
$$\text{TSB}_t = \text{CTL}_t - \text{ATL}_t$$
Acute:Chronic Workload Ratio (Gabbett & Windt 2016):
$$\text{ACWR}_{\text{EWMA}} = \frac{\text{ATL}_t}{\text{CTL}_t}$$
- $\text{ACWR} < 0.80$: Undertraining / Detraining
- $0.80 \le \text{ACWR} \le 1.30$: Optimal Training Sweet Spot
- $1.30 < \text{ACWR} \le 1.50$: Moderate Overreaching
- $\text{ACWR} > 1.50$: Critical Injury Spike Zone

---

## 3. Bioenergetics: Critical Velocity & Dynamic $W'_{\text{bal}}$ / $D'_{\text{bal}}$

### 3.1 Morton 3-Parameter Hyperbolic Bioenergetics (1996)
$$v(t) = CV + \frac{D'}{t - t_0}$$
where $CV$ is Critical Velocity, $D'$ is Anaerobic Distance Capacity, and $t_0$ is anaerobic inertia time.

### 3.2 Skiba Dynamic $W'_{\text{bal}}$ Reconstitution Kinetics (2012, 2015)
$$W'_{\text{bal}}(t) = W'_0 - \int_0^t (P(u) - CP)^+ \cdot e^{-(t-u)/\tau_W} \, du$$
where recovery rate time constant $\tau_W$ depends dynamically on recovery intensity $P_{\text{rec}}$:
$$\tau_W = 546 \cdot e^{-0.01 \cdot (CP - P_{\text{rec}})} + 316 \quad [\text{seconds}]$$

---

## 4. Running Economy & Mechanical Cost of Transport ($C_r$)

### 4.1 Fletcher, Esau, MacIntosh Caloric Unit Running Economy (CURE, 2009)
Energy expenditure using Péronnet & Massicotte (1991) non-protein respiratory quotient indirect calorimetry:
$$\text{Caloric Equivalent} = 3.815 + 1.232 \cdot \text{RER} \quad [\text{kcal}/(\text{L O}_2)]$$
$$\text{Metabolic Rate} = VO_2 \cdot \frac{\text{Caloric Equivalent}}{1000} \cdot \text{bodyMass} \quad [\text{kcal/min}]$$
$$\text{Cost of Transport } C_r = \frac{\text{Metabolic Rate} \cdot 60}{\text{bodyMass} \cdot v_{\text{kmh}}} \quad [\text{kcal}/(\text{kg}\cdot\text{km})]$$

### 4.2 Morin, Dalleau et al. (2005) Spring-Mass Leg Stiffness ($k_{\text{leg}}$)
Sine-wave model of vertical ground reaction force:
$$F_{\max} = m \cdot g \cdot \frac{\pi}{2} \cdot \left( \frac{t_{\text{flight}}}{t_{\text{contact}}} + 1 \right)$$
Vertical center of mass displacement:
$$\Delta y = -\frac{F_{\max} \cdot t_{\text{contact}}^2}{m \cdot \pi^2} + g \cdot \frac{t_{\text{contact}}^2}{8}$$
Leg stiffness:
$$k_{\text{leg}} = \frac{F_{\max}}{\Delta L} \quad [\text{kN/m}]$$

---

## 5. Mader & Heck Metabolic Glycolysis Simulation ($vLa_{\max}$)

### 5.1 Maximal Lactate Steady State ($MLSS$) & Substrate Partitioning
At steady state, pyruvate production from glycolysis equals pyruvate oxidation in mitochondria:
$$vLa_{\text{prod}} = vLa_{\max} \cdot \frac{1}{1 + (K_s / \text{ADP})^n}$$
$$vO_{2,\text{comb}} = VO_2\max \cdot \frac{1}{1 + (K_{m,\text{O2}} / \text{ADP})^m}$$
Substrate partitioning:
$$\text{Fat Oxidation (g/h)} = 60 \cdot \left( \frac{VO_2 \cdot (1 - \text{RER})}{0.293} \right)$$
$$\text{Carbohydrate Oxidation (g/h)} = 60 \cdot \left( \frac{VO_2 \cdot (\text{RER} - 0.707)}{0.293} \right)$$

---

## 6. Neuromuscular Diagnostics: Dynamic Strength Index (DSI)

$$\text{DSI} = \frac{F_{\text{peak, Squat Jump}}}{F_{\text{peak, IMTP}}}$$
- $\text{DSI} < 0.60$: **Ballistic Deficit** (Train high-velocity plyometrics and ballistic jumps).
- $0.60 \le \text{DSI} \le 0.80$: **Optimal Neuromuscular Balance**.
- $\text{DSI} > 0.80$: **Maximal Strength Deficit** (Train heavy isometric/isoinertial resistance strength).

---

## 7. Multi-Model Consensus Race Time Prediction

Combines three independent mathematical frameworks:
1. **Jack Daniels VDOT Aerobic Model**:
   $$t_{\text{Daniels}}(d) = \frac{d}{vVO_2\max \cdot \text{fraction}(d)}$$
2. **Pete Riegel Fatigue Power Law with Dave Cameron Exponent**:
   $$t_{\text{Riegel}}(d_2) = t_1 \cdot \left( \frac{d_2}{d_1} \right)^{b(d_2)}$$
   where $b(d) = 1.05 + 0.005 \cdot \ln(d / 5000)$.
3. **Critical Velocity 2-Parameter Bioenergetic Limit**:
   $$t_{\text{CV}}(d) = \frac{d - D'}{CV}$$
Consensus is computed via reliability variance weighting, eliminating individual model biases.

---

## 8. Summary of Competitive Supremacy

| Metric | Commercial Competitors (Garmin, Strava, Apple) | Runcyra Sovereign Engine |
| :--- | :--- | :--- |
| **$VO_2\max$** | Simple GPS / HR lookup table, distorted by hills and heat | Daniels-Gilbert + Uth-Sørensen + Minetti 5th-order grade + Coyle cardiac drift + altitude & thermal derating |
| **Training Load** | Simple rolling 7-day volume or linear EPOC heuristic | Banister Gender-Specific Exponential TRIMP + Lucia 3-Zone + Coupled EWMA ACWR (Gabbett & Windt) |
| **Running Economy** | None or simple vertical oscillation heuristic | Fletcher CURE kcal/(kg·km) + di Prampero + Morin spring-mass leg stiffness $k_{\text{leg}}$ |
| **Anaerobic Work** | Static 100% capacity assumption | Skiba Dynamic $W'_{\text{bal}} / D'_{\text{bal}}$ differential reconstitution with variable $\tau_W$ kinetics |
| **Metabolic Thresholds** | Generic 85% HRmax or 20-min FTP percentage | Mader & Heck $vLa_{\max}$ glycolysis simulation + Modified Dmax curve fitting |
| **Decoupling** | Raw pace:HR ratio (broken by any hill or change of wind) | Minetti Grade-Adjusted Pace ($v_{\text{GAP}}$) + Net HRR Efficiency Factor |
| **Strength / Power** | Subjective 1-10 exertion slider | Dual force plate IMTP RFD bands + Samozino Sprint FVP + Dynamic Strength Index (DSI) |
| **Cryptographic Proof** | None (trivially editable in GPX / FIT files) | Post-Quantum ML-DSA-87 / HMAC-SHA256 zero-trust cryptographic attestations |
