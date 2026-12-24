# Pipeline Math, Module API & Implementation Notes

This document summarizes the algorithms, interfaces, calibration constants, and subtle implementation details across all five MATLAB modules in `matlab/DigitalTwin/`.

---

## 1. Hand Model (`matlab/DigitalTwin/Hand Model/`)

### Coordinate Frame & Kinematics (`createHandModel.m`)
- **Origin:** Center of the wrist. Units: **meters**.
- **Axes (right hand, palm facing down):**
  - `+Y`: along fingers
  - `+X`: toward little-finger side
  - `+Z`: out of the back of the hand (fingers curl toward `-Z`)
- **Actuated joints (15 total, `DataFormat = 'row'`):**
  - Palm chain: `Palm_Yaw` (`+Z`) → `Palm_Pitch` (`-X`) → `Palm_Roll` (`+Y`)
  - 4 fingers (`Index`, `Middle`, `Ring`, `Little`), each with 3 revolute flexion joints (`J1`, `J2`, `J3` about `-X`, positive = bend toward palm) plus a fixed `*_tip` body.

| Body | Base X (m) | Base Y (m) | `L1` (m) | `L2` (m) | `L3` (m) | Radius (m) |
| --- | --- | --- | --- | --- | --- | --- |
| `palm` | — | — | Width `0.085` | Length `0.090` | Thick `0.020` | — |
| `Index` | `-0.030` | `0.090` | `0.040` | `0.025` | `0.020` | `0.0085` |
| `Middle` | `-0.010` | `0.090` | `0.045` | `0.028` | `0.022` | `0.0090` |
| `Ring` | `0.010` | `0.090` | `0.042` | `0.026` | `0.020` | `0.0085` |
| `Little` | `0.030` | `0.090` | `0.033` | `0.020` | `0.018` | `0.0075` |

### Key Functions
- `hand = createHandModel()` — Returns struct with `robot`, `fingerNames`, `jointIndex (4x3)`, `orientIndex (1x3)`, `tipBodies`, and `geom`.
- `q = setFingerAngles(hand, angles)` — Accepts `4×3`, `5×3` (thumb dropped), `1×4`, or `1×5` (thumb dropped). For 1D base angles, computes coupled joints: `J2 = 0.8 * J1`, `J3 = 0.6 * J1`.
- `q = updateHandOrientation(hand, q, eulerDeg)` — Writes `[roll pitch yaw]` in degrees into `q(hand.orientIndex)`.
- `drawHand(hand, q, ax)` — Caches graphic handles in `axes` appdata (`'handPlot'`) and updates vertex/surface coordinates only each frame for high FPS in MATLAB Online.

---

## 2. Signal Processing (`matlab/DigitalTwin/Processing/`)

### Flex Channel Pipeline (`processFlexData.m`)
1. **EMA Low-Pass Filter (`lowpassFilter.m`)**:
   $$y_k = \alpha x_k + (1 - \alpha) y_{k-1}, \quad \alpha = 0.2$$
   State is held in a `persistent` variable (`stateFlex`).
2. **Calibration (`calibrateFlex.m`)**:

   | Sensor | `minVal` (Straight ADC) | `maxVal` (Bent ADC) | `maxAngle` (deg) | Direction on Bend |
   | --- | --- | --- | --- | --- |
   | Flex 1 | `1600` | `1400` | `90°` | Decreasing ADC |
   | Flex 2 | `1600` | `1400` | `40°` | Decreasing ADC |
   | Flex 3 | `1600` | `1400` | `40°` | Decreasing ADC |
   | Flex 4 | `1200` | `1400` | `60°` | Increasing ADC |

3. **Linear Mapping & Clamping (`flexToAngle.m`)**:
   $$\theta_i = \mathrm{clamp}\!\left((x_i - \mathrm{minVal}_i)\cdot\frac{\mathrm{maxAngle}_i}{\mathrm{maxVal}_i - \mathrm{minVal}_i},\; 0,\; \mathrm{maxAngle}_i\right)$$
   Because the denominator preserves sign, both increasing and decreasing ADC polarities work identically.

### IMU Orientation Fusion (`processIMUData.m` → `estimateOrientation.m`)
1. **Resting Gyroscope Bias Removal** (`rad/s` → `deg/s`):
   - `gyroBiasX = -0.140 rad/s`
   - `gyroBiasY =  0.018 rad/s`
   - `gyroBiasZ =  0.012 rad/s`
2. **Accelerometer Tilt Angles** (`deg`):
   $$\phi_{\mathrm{acc}} = \mathrm{atan2}(a_y, a_z)\cdot\frac{180}{\pi}, \qquad \theta_{\mathrm{acc}} = \mathrm{atan2}(-a_x, \sqrt{a_y^2 + a_z^2})\cdot\frac{180}{\pi}$$
3. **Complementary Filter** (`alpha = 0.96`):
   $$\phi_k = \alpha(\phi_{k-1} + g_x \Delta t) + (1-\alpha)\phi_{\mathrm{acc}}$$
   $$\theta_k = \alpha(\theta_{k-1} + g_y \Delta t) + (1-\alpha)\theta_{\mathrm{acc}}$$
   $$\psi_k = \psi_{k-1} + g_z \Delta t$$
   *(Yaw is unobservable from gravity alone and will slowly drift without a magnetometer.)*

---

## 3. Synthetic Sensors (`matlab/DigitalTwin/Synthetic Sensor/`)

- `generateFlexData(scenario, duration, fs, noiseStd)` — 5-channel (`Thumb, Index, Middle, Ring, Little`) 12-bit ADC generator with `pchip` interpolation and per-finger lag `[0.00, 0.03, 0.05, 0.07, 0.09] s`. Scenarios: `'open'`, `'close'`, `'individual'`, `'fist'`, `'grasp'`, `'cycle'`.
- `generateIMUData(scenario, duration, fs, accNoise, gyroNoise)` — ZYX Euler model outputting accel in `g`, gyro in `deg/s` (with bias `[0.5, -0.3, 0.2] deg/s`), and ground-truth `euler`. Scenarios: `'still'`, `'roll'`, `'pitch'`, `'yaw'`, `'rotate'`, `'wave'`.
- `simulateDemonstration(numDemos, duration_sec, fs)` — Deletes old `sim_demo_*.mat` files in `../Robot Learning/` and generates `numDemos × 8` labeled trajectories (default `3 × 8 = 24`, `4 s @ 50 Hz`). Uses smoothstep ramp-up (25%), hold (50%), and ramp-down (25%) envelopes.

---

## 4. Robot Learning (`matlab/DigitalTwin/Robot Learning/`)

- `[XTrain, YTrain, XTest, YTest] = buildLearningDataset(fs)` — Default `fs = 50 Hz`:
  1. Loads all `sim_demo_*.mat` files in its directory.
  2. Linearly interpolates missing (`NaN`) values.
  3. Applies an embedded 1st-order low-pass filter (`cutoff = 5 Hz`).
  4. Concatenates 10 features per sample (`4 Flex + 6 IMU`).
  5. Applies Z-score normalization (saves `sim_normalization_params.mat` containing `mu`, `sigma`).
  6. Performs an 80/20 random train/test split (saves `Simulated_RobotLearningDataset.mat`).
- `verifyRobotLearning(actionFilter, totalDuration_sec)` — Loads matching `sim_demo_*.mat` files and animates them on the 3D `rigidBodyTree` hand model at up to 15 fps with adaptive frame dropping.

---

## Known Notes & Minor Quirks

These are preserved verbatim from the original codebase and documented here for clarity:

1. **Docstring typo in `updateHandOrientation.m`**: Line 4 states `q : 1x18 configuration`, which is a holdover from an earlier 5-finger model; the actual 4-finger `createHandModel()` produces a `1×15` row vector.
2. **Unit differences across modules**:
   - Real ESP32 / `Processing`: flex raw ADC (`0–4095`), IMU accel in `m/s²`, gyro in `rad/s`.
   - `generateFlexData.m` / `generateIMUData.m`: 5-channel flex raw ADC, accel in `g`, gyro in `deg/s`.
   - `simulateDemonstration.m`: 4-channel flex already in **degrees**, accel in `m/s²` (`g = 9.81`), gyro in `deg/s`.
3. **Re-running `Processing` tests**: Because `lowpassFilter.m` and `estimateOrientation.m` use `persistent` state, call `clear lowpassFilter estimateOrientation` before starting a fresh recording session if you want to reset filter state and orientation angles to zero.
4. **Resetting `simulateDemonstration.m` files**: Running `simulateDemonstration()` clears existing `sim_demo_*.mat` files in `Robot Learning/` before writing the new batch.
