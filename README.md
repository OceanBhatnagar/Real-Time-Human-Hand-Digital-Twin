# Real-Time Human Hand Digital Twin

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform: ESP32](https://img.shields.io/badge/Platform-ESP32-E7352C.svg)](firmware/MASTERCODE/MASTERCODE.ino)
[![MATLAB: Robotics System Toolbox](https://img.shields.io/badge/MATLAB-Robotics%20System%20Toolbox-0076A8.svg)](matlab/DigitalTwin)
[![Telemetry: MQTT 50Hz](https://img.shields.io/badge/MQTT-50%20Hz%20EMQX-660066.svg)](docs/HARDWARE.md)

A wearable-sensor-driven **Real-Time Human Hand Digital Twin** built with an **ESP32**, four **flex sensors**, an **MPU6050 6-DoF IMU**, **MQTT** telemetry, and a **MATLAB** simulation, signal-processing, 3D kinematic visualization, and robot-learning pipeline.

The system captures live finger flexion and wrist orientation at **50 Hz**, streams packets over Wi-Fi/MQTT (with full MATLAB Online WebSocket compatibility), filters and fuses sensor readings in real time, drives a **15-DoF `rigidBodyTree` 3D hand model**, and includes a synthetic sensor suite plus **24 pre-generated gesture demonstrations** across 8 actions for downstream machine-learning / imitation-learning workflows.

---

## System Architecture

```mermaid
flowchart LR
    subgraph Hardware["Wearable Glove (ESP32 Firmware)"]
        F["4x Flex Sensors\n(GPIO 34, 35, 32, 33)\n12-bit ADC"]
        I["MPU6050 6-DoF IMU\n(I2C: SDA 25, SCL 26)"]
        E["ESP32 @ 50 Hz\n(MASTERCODE.ino)"]
        F --> E
        I --> E
    end

    subgraph Transport["MQTT Telemetry"]
        B["EMQX Broker\nTCP :1883 / WS :8083 / WSS :8084"]
    end

    subgraph MATLAB["MATLAB Digital Twin"]
        C["Communication\nesp32_mqtt_live.m"]
        P["Processing\nEMA + Flex Calibration\nComplementary Filter"]
        H["Hand Model\nrigidBodyTree (15 DoF)\nFast Custom Renderer"]
        S["Synthetic Sensor\nFlex, IMU & Gesture\nDemo Generators"]
        L["Robot Learning\nDataset Builder &\n3D Verification Player"]
    end

    E -->|"CSV @ 50 Hz"| B
    B --> C
    B --> P
    P --> H
    S -->|"24 .mat demos"| L
    L --> H
```

---

## Visual Showcase & Results

### 1. 3D Digital Twin — All 8 Verified Gestures (`verifyRobotLearning.m`)

All eight labeled gesture trajectories replayed on the 15-DoF `rigidBodyTree` hand model using the custom vertex-updating renderer (`drawHand.m`):

| 1. Fist | 2. HookGrip | 3. OpenHand | 4. Peace |
| :---: | :---: | :---: | :---: |
| ![Fist gesture](docs/images/01_fist.png) | ![HookGrip gesture](docs/images/02_hook_grip.png) | ![OpenHand gesture](docs/images/03_open_hand.png) | ![Peace gesture](docs/images/04_peace.png) |

| 5. Pinch | 6. Point | 7. Rock | 8. Wave |
| :---: | :---: | :---: | :---: |
| ![Pinch gesture](docs/images/05_pinch.png) | ![Point gesture](docs/images/06_point.png) | ![Rock gesture](docs/images/07_rock.png) | ![Wave gesture](docs/images/08_wave.png) |

### 2. Standalone Kinematic Hand Model (`Test_HandModel.m`)

<p align="center">
  <img src="docs/images/hand_model_standalone.png" alt="Standalone 3D kinematic hand model" width="320" />
</p>

### 3. Live ESP32 Hardware Telemetry & Signal Processing

| ESP32 50 Hz Serial Stream (`MASTERCODE.ino`) | Live MQTT Stream (`esp32_mqtt_live.m`) |
| :---: | :---: |
| ![ESP32 50 Hz serial monitor](docs/images/esp32_serial_50hz.png) | ![ESP32 MQTT live plot](docs/images/esp32_mqtt_live_stream.png) |

| Live Processing — Dynamic Motion (`Test_Processing_live.m`) | Live Processing — Steady State (`Test_Processing_live.m`) |
| :---: | :---: |
| ![Live processing dynamic test](docs/images/live_processing_dynamic.png) | ![Live processing steady state](docs/images/live_processing_steady.png) |

---

## Key Features

- **Drift-Free 50 Hz Embedded Acquisition (`firmware/MASTERCODE`)**: ESP32 reads four 12-bit ADC flex channels and an MPU6050 IMU over custom I2C pins (`SDA=25`, `SCL=26`), scheduling transmissions strictly every `20 ms` with lag-compensation logic and automatic Wi-Fi / MQTT reconnection.
- **MATLAB Online–Ready MQTT Streaming (`Communication`)**: Automatic route fallback (`ws://broker.emqx.io:8083` → `wss://broker.emqx.io:8084` → `tcp://broker.emqx.io:1883`), loopback self-test, live 3-panel plotting, packet-rate readout, and automatic CSV logging.
- **Real-Time Signal Processing & Sensor Fusion (`Processing`)**:
  - Stateful **Exponential Moving Average (EMA)** low-pass filter (`alpha = 0.2`) for flex channels.
  - Bidirectional linear flex calibration supporting both **decreasing** (`Flex 1–3`) and **increasing** (`Flex 4`) ADC polarity, clamped to each finger's physical range.
  - **Complementary filter** (`alpha = 0.96`) fusing accelerometer tilt with bias-corrected gyroscope integration for 3D wrist roll, pitch, and yaw.
- **High-Speed 3D Kinematic Hand Model (`Hand Model`)**:
  - Four-finger articulated `rigidBodyTree` (Index, Middle, Ring, Little; 3 flexion joints per finger + 3 palm orientation joints = **15 actuated revolute DoF**).
  - Custom vertex-updating renderer (`drawHand.m`) styled with translucent palm, metacarpals, forearm bones, orange phalanx bounding boxes, cyan joint spheres, and palm coordinate triad — built to run smoothly in **MATLAB Online** where repeated `show()` calls are slow.
- **Synthetic Data Generation (`Synthetic Sensor`)**:
  - Physics-inspired 5-channel flex ADC generator (6 scenarios) and 6-DoF MPU6050 ZYX-Euler generator (6 scenarios) with configurable sampling rate, bias, and Gaussian noise.
  - Multi-gesture demonstration generator producing smoothstep-enveloped labeled trajectories across **8 gestures** (`OpenHand`, `Fist`, `Pinch`, `Point`, `Peace`, `Rock`, `HookGrip`, `Wave`).
- **Robot Learning Dataset & Verification (`Robot Learning`)**:
  - Includes **24 pre-generated demonstration `.mat` files** (8 gestures × 3 trials, 4 s @ 50 Hz).
  - Self-contained dataset builder (`buildLearningDataset.m`, zero Signal Processing Toolbox dependency) performing NaN interpolation, 5 Hz first-order low-pass filtering, Z-score normalization, and 80/20 train/test splitting.
  - Time-paced 3D verification player (`verifyRobotLearning.m`) with adaptive frame-dropping for smooth playback.

---

## Repository Structure

```text
human-hand-digital-twin/
├── firmware/
│   └── MASTERCODE/
│       ├── MASTERCODE.ino             # ESP32 50 Hz acquisition & MQTT publisher
│       └── secrets.h.example          # Template for Wi-Fi & MQTT config (copy to secrets.h)
├── matlab/
│   └── DigitalTwin/
│       ├── Communication/
│       │   └── esp32_mqtt_live.m      # Live MQTT client, loopback test, plotter & CSV logger
│       ├── Hand Model/
│       │   ├── createHandModel.m      # 15-DoF rigidBodyTree builder (palm + 4 fingers)
│       │   ├── drawHand.m             # Fast vertex-updating 3D hand renderer
│       │   ├── setFingerAngles.m      # Maps 4x3, 5x3, 1x4, or 1x5 deg angles to config q
│       │   ├── updateHandOrientation.m# Writes [roll pitch yaw] (deg) into config q
│       │   └── Test_HandModel.m       # Standalone pose-sequence demo (no hardware required)
│       ├── Processing/
│       │   ├── calibrateFlex.m        # Per-channel ADC resting/bent limits & max angles
│       │   ├── lowpassFilter.m        # Persistent EMA low-pass filter (alpha = 0.2)
│       │   ├── flexToAngle.m          # Bidirectional linear ADC-to-degree mapping + clamp
│       │   ├── processFlexData.m      # Flex pipeline wrapper (EMA -> angle)
│       │   ├── estimateOrientation.m  # Complementary filter with gyro bias correction
│       │   ├── processIMUData.m       # IMU pipeline wrapper
│       │   └── Test_Processing_live.m # Live MQTT -> Processing -> 3-panel plot & CSV logger
│       ├── Synthetic Sensor/
│       │   ├── generateFlexData.m     # 5-channel synthetic ADC generator (6 scenarios)
│       │   ├── generateIMUData.m      # Synthetic MPU6050 ZYX-Euler generator (6 scenarios)
│       │   ├── simulateDemonstration.m# Generates 24 labeled 8-gesture .mat demonstrations
│       │   ├── test_generateFlexData.m# Visual test across all 6 flex scenarios
│       │   └── Test_generateimudata.m # Visual test across still/rotate/wave IMU scenarios
│       └── Robot Learning/
│           ├── buildLearningDataset.m # Builds normalized 80/20 ML train/test dataset
│           ├── verifyRobotLearning.m  # Time-paced 3D replay verifier for demo .mat files
│           └── sim_demo_*.mat         # 24 pre-generated demos (8 gestures x 3 trials)
├── docs/
│   ├── HARDWARE.md                    # Pinout, wiring, power notes & MQTT packet specification
│   ├── PIPELINE_AND_MODULES.md        # Detailed module API, math & known implementation notes
│   └── images/                        # 8 gesture captures, standalone model & live telemetry plots
├── .gitignore
├── LICENSE
└── README.md
```

---

## Hardware Summary

| Component | ESP32 Pin | Notes |
| --- | --- | --- |
| Flex Sensor 1 (Index) | `GPIO 34` | 12-bit ADC input-only pin (0–4095) |
| Flex Sensor 2 (Middle) | `GPIO 35` | 12-bit ADC input-only pin (0–4095) |
| Flex Sensor 3 (Ring) | `GPIO 32` | 12-bit ADC |
| Flex Sensor 4 (Little) | `GPIO 33` | 12-bit ADC |
| MPU6050 `SDA` | `GPIO 25` | Custom I2C bus (`Wire.begin(25, 26)`) |
| MPU6050 `SCL` | `GPIO 26` | Custom I2C bus (`Wire.begin(25, 26)`) |

See [docs/HARDWARE.md](docs/HARDWARE.md) for the full wiring guide, voltage-divider considerations, and MQTT packet format.

### Telemetry Packet Format (11-field CSV)

```text
millis,flex1,flex2,flex3,flex4,ax,ay,az,gx,gy,gz
```

| Field | Units / Type | Description |
| --- | --- | --- |
| `millis` | `ms` (`unsigned long`) | ESP32 monotonic timestamp |
| `flex1..flex4` | raw ADC (`0–4095`) | 12-bit flex sensor readings |
| `ax, ay, az` | `m/s²` (`float`) | MPU6050 linear acceleration |
| `gx, gy, gz` | `rad/s` (`float`) | MPU6050 angular velocity |

---

## Software Requirements

### Arduino / ESP32 Firmware
- **Arduino IDE** (2.x recommended) or PlatformIO with the **ESP32 board package**
- Libraries:
  - `WiFi` (built-in with ESP32 core)
  - `Wire` (built-in)
  - `Adafruit MPU6050`
  - `Adafruit Unified Sensor`
  - `PubSubClient`

### MATLAB
- **MATLAB** (desktop or **MATLAB Online**)
- **Robotics System Toolbox** (required for `Hand Model` and `verifyRobotLearning.m`)
- **MQTT support** (`mqttclient`, available in MATLAB Online / Industrial Communication Toolbox) for live streaming scripts
- **No Signal Processing Toolbox required** (`buildLearningDataset.m` embeds its own first-order low-pass filter)

---

## Getting Started

### 1. Configure & Flash the ESP32

1. Open `firmware/MASTERCODE/` and copy `secrets.h.example` to `secrets.h`:
   ```bash
   cp firmware/MASTERCODE/secrets.h.example firmware/MASTERCODE/secrets.h
   ```
2. Edit `firmware/MASTERCODE/secrets.h` with your Wi-Fi SSID, password, and a unique MQTT topic:
   ```cpp
   #define WIFI_SSID     "YOUR_WIFI_SSID"
   #define WIFI_PASSWORD "YOUR_WIFI_PASSWORD"

   #define MQTT_SERVER   "broker.emqx.io"
   #define MQTT_PORT     1883
   #define MQTT_TOPIC    "your_namespace/esp32/sensors"
   ```
   > **Security note:** `firmware/MASTERCODE/secrets.h` is listed in `.gitignore` so your credentials are never committed to version control.
3. Open `firmware/MASTERCODE/MASTERCODE.ino` in Arduino IDE, select your ESP32 board and COM port, install the required libraries, and upload.
4. Open Serial Monitor at **115200 baud**. Confirm you see `MPU6050 OK`, `WiFi connected`, `Attempting MQTT connection...connected`, and `SENT: ...` lines streaming at ~50 Hz.

### 2. Match the MQTT Topic in MATLAB

Update the `topic` variable to match `MQTT_TOPIC` in `secrets.h` in both live scripts:
- [esp32_mqtt_live.m](matlab/DigitalTwin/Communication/esp32_mqtt_live.m)
- [Test_Processing_live.m](matlab/DigitalTwin/Processing/Test_Processing_live.m)

### 3. Run the Modules in MATLAB

You can test the entire MATLAB stack **with or without physical hardware**:

#### A. Standalone 3D Hand Model Demo (No Hardware Needed)
```matlab
addpath(genpath('matlab/DigitalTwin'));
run('matlab/DigitalTwin/Hand Model/Test_HandModel.m');
```
Cycles smoothly through `Open`, `Point`, `Peace`, `Fist`, `Rock`, `Tilted open`, and `Wave` poses.

#### B. Synthetic Sensor Tests (No Hardware Needed)
```matlab
run('matlab/DigitalTwin/Synthetic Sensor/test_generateFlexData.m');
run('matlab/DigitalTwin/Synthetic Sensor/Test_generateimudata.m');
```

#### C. Generate Demonstrations, Build Dataset & Verify in 3D (No Hardware Needed)
```matlab
addpath(genpath('matlab/DigitalTwin'));

% Optional: regenerate the 24 .mat gesture demos (already included in repo)
simulateDemonstration(3, 4, 50);

% Build normalized 80/20 train/test split (10 features: 4 flex + 6 IMU)
[XTrain, YTrain, XTest, YTest] = buildLearningDataset(50);

% Play all 8 gestures on the 3D hand model in 60 seconds
verifyRobotLearning('all', 60);

% Or inspect a single gesture
verifyRobotLearning('Wave', 10);
```

#### D. Live MQTT Stream Viewer (Requires ESP32)
```matlab
run('matlab/DigitalTwin/Communication/esp32_mqtt_live.m');
```
Performs a loopback self-test, subscribes to your ESP32 topic, plots raw flex/accel/gyro data in real time, prints packet rate every 2 s, and saves `esp32_log.csv` when you close the figure.

#### E. Live Sensor Processing Pipeline (Requires ESP32)
```matlab
addpath(genpath('matlab/DigitalTwin'));
run('matlab/DigitalTwin/Processing/Test_Processing_live.m');
```
Runs the real-time EMA filter, flex angle calibration, and complementary IMU orientation filter on live ESP32 packets, plots raw vs. processed signals, and saves `live_processing_test.csv` on exit.

---

## Gesture Dataset Overview

The repository ships with **24 labeled demonstrations** in `matlab/DigitalTwin/Robot Learning/` (`3 trials × 8 gestures`, `4 s @ 50 Hz = 200 samples/file`, `4,800 total samples`):

| Gesture | Target Finger Angles `[Idx, Mid, Ring, Lit]` (deg) | Wrist Motion |
| --- | --- | --- |
| `OpenHand` | `[0, 0, 0, 0]` | Neutral |
| `Fist` | `[90, 40, 40, 60]` | Neutral |
| `Pinch` | `[90, 40, 0, 0]` | Neutral |
| `Point` | `[0, 40, 40, 60]` | Neutral |
| `Peace` | `[0, 0, 40, 60]` | Neutral |
| `Rock` | `[0, 40, 40, 0]` | Neutral |
| `HookGrip` | `[45, 25, 25, 35]` | Pitch `-25°` envelope |
| `Wave` | `[12, 12, 12, 12]` | Pitch `-20°` envelope, Roll `±30° @ 1.2 Hz` |

Each `.mat` file stores a MATLAB `table` named `demoData` with columns `Time` (`N×1`), `FlexSensors` (`N×4`), `IMU` (`N×6`: `[Ax Ay Az Gx Gy Gz]`), and `Label` (`N×1` string).

---

## Documentation

- [Hardware, Wiring & Telemetry Spec](docs/HARDWARE.md)
- [Pipeline Math, Module API & Known Notes](docs/PIPELINE_AND_MODULES.md)

---

## Roadmap / Next Steps

- Connect `Test_Processing_live.m` directly to `drawHand()` for a single end-to-end **live ESP32 → 3D Digital Twin** script.
- Add a 5th flex sensor for **thumb articulation** (the synthetic generators and `setFingerAngles.m` already include 5-finger support hooks).
- Add an interactive calibration wizard to automatically record resting/bent ADC limits and gyro bias per user.
- Train and benchmark gesture classifiers (SVM, Random Forest, LSTM/1D-CNN) using `Simulated_RobotLearningDataset.mat` and live logged CSVs.
- Use private authenticated MQTT (TLS on port `8883` / `8884`) instead of a public broker for deployment.

---

## License

This project is released under the [MIT License](LICENSE).
