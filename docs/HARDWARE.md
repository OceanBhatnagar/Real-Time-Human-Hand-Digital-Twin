# Hardware, Wiring & MQTT Telemetry Specification

This guide documents the physical hardware setup, ESP32 pin mapping, sensor calibration polarity, and MQTT telemetry format implemented in [MASTERCODE.ino](../firmware/MASTERCODE/MASTERCODE.ino).

---

## Bill of Materials

- **ESP32 Dev Module** (with Wi-Fi and 12-bit ADC)
- **4× Flex Sensors** (2.2" or 4.5" resistive bend sensors, one each for Index, Middle, Ring, Little)
- **4× Voltage-Divider Resistors** (value matched to your flex sensors' nominal resistance, typically 10 kΩ–47 kΩ)
- **1× MPU6050** 6-axis Accelerometer + Gyroscope breakout module (I2C, 3.3 V logic)
- Breadboard / prototype glove, jumper wires, USB data cable, and 5 V power bank (optional for untethered use)

---

## Pinout & Wiring

### Flex Sensors (12-bit ADC)

Each flex sensor is wired in a voltage divider referenced to `3.3 V` and `GND` (never feed 5 V into an ESP32 ADC pin).

| Channel | Finger | ESP32 GPIO | ADC Unit | Notes |
| --- | --- | --- | --- | --- |
| `FLEX1` | Index | `GPIO 34` | ADC1_CH6 | Input-only, safe with Wi-Fi enabled |
| `FLEX2` | Middle | `GPIO 35` | ADC1_CH7 | Input-only, safe with Wi-Fi enabled |
| `FLEX3` | Ring | `GPIO 32` | ADC1_CH4 | ADC1, safe with Wi-Fi enabled |
| `FLEX4` | Little | `GPIO 33` | ADC1_CH5 | ADC1, safe with Wi-Fi enabled |

> All four channels intentionally use **ADC1** pins because ESP32 **ADC2** cannot be used concurrently with Wi-Fi.

### MPU6050 IMU (Custom I2C Bus)

`MASTERCODE.ino` initializes I2C on custom pins via `Wire.begin(25, 26)`:

| MPU6050 Pin | ESP32 Pin | Notes |
| --- | --- | --- |
| `VCC` | `3V3` | 3.3 V power |
| `GND` | `GND` | Common ground |
| `SDA` | `GPIO 25` | I2C Data |
| `SCL` | `GPIO 26` | I2C Clock |

If the MPU6050 is not detected during boot, the firmware prints `MPU6050 NOT detected! Sending zeros for IMU values.` and continues streaming flex data so you can still test the flex channels.

---

## Firmware Timing & Reliability

| Parameter | Value | Description |
| --- | --- | --- |
| Serial baud rate | `115200` | Debug & packet echo |
| ADC resolution | `12-bit` (`0–4095`) | `analogReadResolution(12)` |
| Send interval | `20 ms` (**50 Hz**) | Drift-compensated (`lastSend += SEND_INTERVAL_MS`) |
| Lag safety reset | `> 20 ms` behind | Prevents burst flooding after Wi-Fi stalls |
| MQTT buffer size | `256 bytes` | Holds CSV packet + topic header |
| MQTT keep-alive | `30 s` | `client.setKeepAlive(30)` |
| MQTT retry delay | `5000 ms` | Non-blocking reconnect backoff |
| Client ID | `ESP32Client-<EfuseMAC>` | Unique per ESP32 board |

---

## MQTT Broker & Packet Specification

- **Default Broker:** `broker.emqx.io`
  - ESP32 TCP port: `1883`
  - MATLAB WebSocket port: `8083` (`ws://broker.emqx.io`) — preferred for MATLAB Online
  - MATLAB Secure WebSocket port: `8084` (`wss://broker.emqx.io`)
  - MATLAB TCP port: `1883` (`tcp://broker.emqx.io`)
- **Topic:** Configured via `MQTT_TOPIC` in `firmware/MASTERCODE/secrets.h` (must match `topic` in `esp32_mqtt_live.m` and `Test_Processing_live.m`).
- **Payload Format:** Plain-text CSV string (11 fields, max buffer 200 bytes):

```text
%lu,%d,%d,%d,%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f
millis,flex1,flex2,flex3,flex4,ax,ay,az,gx,gy,gz
```

Example packet:
```text
14260,1582,1594,1570,1248,-0.124,0.342,9.795,-0.138,0.015,0.011
```

> **Security note:** `broker.emqx.io` is a **public** unauthenticated broker for rapid prototyping. Anyone who knows your topic string can read or publish to it. Use a unique random topic name for testing, and switch to a private broker with TLS and credentials for any sensitive deployment.
