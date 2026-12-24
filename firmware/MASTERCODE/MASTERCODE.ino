
#include <WiFi.h>
#include <Wire.h>
#include <Adafruit_MPU6050.h>
#include <Adafruit_Sensor.h>
#include <PubSubClient.h>
#include "secrets.h"

// ---------- WiFi ----------
// Copy secrets.h.example to secrets.h and fill in your own credentials.
const char* ssid     = WIFI_SSID;
const char* password = WIFI_PASSWORD;

// ---------- MQTT ----------
const char* mqtt_server = MQTT_SERVER;
const int   mqtt_port   = MQTT_PORT;
const char* mqtt_topic  = MQTT_TOPIC;

WiFiClient espClient;
PubSubClient client(espClient);
Adafruit_MPU6050 mpu;
bool mpuOK = false;

// ---------- Flex sensor pins ----------
#define FLEX1 34
#define FLEX2 35
#define FLEX3 32
#define FLEX4 33

// ---------- Timing ----------
const unsigned long SEND_INTERVAL_MS = 20;      // Target: Exactly 50 Hz
const unsigned long MQTT_RETRY_MS    = 5000;
unsigned long lastSend = 0;
unsigned long lastMqttAttempt = 0;

void setup_wifi() {
  Serial.print("Connecting to WiFi: ");
  Serial.println(ssid);
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(ssid, password);

  unsigned long start = millis();
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
    if (millis() - start > 20000) {   
      Serial.println("\nWiFi timeout, retrying...");
      WiFi.disconnect();
      WiFi.begin(ssid, password);
      start = millis();
    }
  }
  Serial.println("\nWiFi connected");
  Serial.print("IP: ");
  Serial.println(WiFi.localIP());
}

void mqttReconnect() {
  if (millis() - lastMqttAttempt < MQTT_RETRY_MS) return;
  lastMqttAttempt = millis();

  Serial.print("Attempting MQTT connection...");
  String clientId = "ESP32Client-" + String((uint32_t)ESP.getEfuseMac(), HEX);

  if (client.connect(clientId.c_str())) {
    Serial.println("connected");
  } else {
    Serial.print("failed, rc=");
    Serial.print(client.state());
    Serial.println(" (retry in 5 s)");
  }
}

void setup() {
  Serial.begin(115200);
  delay(500);
  
  // ESP32 ADC Resolution
  analogReadResolution(12);

  // Custom I2C pins for MPU6050
  Wire.begin(25, 26);
  mpuOK = mpu.begin();
  if (mpuOK) {
    Serial.println("MPU6050 OK");
  } else {
    Serial.println("MPU6050 NOT detected! Sending zeros for IMU values.");
  }

  setup_wifi();

  client.setServer(mqtt_server, mqtt_port);
  client.setBufferSize(256);
  client.setKeepAlive(30);
  
  // Initialize timing
  lastSend = millis(); 
}

void loop() {
  // Keep WiFi alive
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("WiFi lost, reconnecting...");
    WiFi.disconnect();
    WiFi.begin(ssid, password);
    delay(1000);
    return;
  }

  // Keep MQTT alive
  if (!client.connected()) {
    mqttReconnect();
    return;
  }
  client.loop();

  // Precision Timing: Compensate for the execution overhead
  unsigned long currentMillis = millis();
  if (currentMillis - lastSend >= SEND_INTERVAL_MS) {
    
    // Advance the target time strictly by 20ms to prevent drift
    lastSend += SEND_INTERVAL_MS; 
    
    // Safety catch: if we lagged severely (e.g. WiFi reconnect blocking execution), reset the counter
    if (currentMillis - lastSend > SEND_INTERVAL_MS) {
        lastSend = currentMillis;
    }

    // Read Sensors
    int flex1 = analogRead(FLEX1);
    int flex2 = analogRead(FLEX2);
    int flex3 = analogRead(FLEX3);
    int flex4 = analogRead(FLEX4);

    float ax = 0, ay = 0, az = 0, gx = 0, gy = 0, gz = 0;
    if (mpuOK) {
      sensors_event_t a, g, temp;
      mpu.getEvent(&a, &g, &temp);
      ax = a.acceleration.x;
      ay = a.acceleration.y;
      az = a.acceleration.z;
      gx = g.gyro.x;
      gy = g.gyro.y;
      gz = g.gyro.z;
    }

    // Format and Publish
    char packet[200];
    snprintf(packet, sizeof(packet),
             "%lu,%d,%d,%d,%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f",
             currentMillis, flex1, flex2, flex3, flex4,
             ax, ay, az, gx, gy, gz);

    bool ok = client.publish(mqtt_topic, packet);
    
    // Output to Serial (Optional: comment this out to save a few microseconds if needed)
    Serial.print(ok ? "SENT: " : "FAILED: ");
    Serial.println(packet);
  }
}