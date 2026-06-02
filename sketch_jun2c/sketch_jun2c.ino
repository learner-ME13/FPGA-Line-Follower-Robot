#include <WiFi.h>
#include <HTTPClient.h>

const char* ssid = "HONOR X8c";
const char* password = "9876543210";
const char* googleScriptUrl = "https://script.google.com/macros/s/AKfycbyboqoKw6bZeTX9g3-PKbFzdi5IDdo0pEQVzV9KiDZgSszx2GH5zkZLV3u6tlYwF5J-wg/exec";

void setup() {
    Serial.begin(115200);
    Serial1.begin(9600, SERIAL_8N1, 20, 21);  // RX=GPIO20, TX=GPIO21

    WiFi.begin(ssid, password);
    while (WiFi.status() != WL_CONNECTED) {
        delay(500); Serial.print(".");
    }
    Serial.println("\nConnected to WiFi!");
}

void loop() {
    if (Serial1.available()) {
        String line = Serial1.readStringUntil('\n');
        line.trim();

        Serial.println("FPGA Telemetry: " + line);

        int stateVal = 0, irVal = 0, cmdVal = 0, spdVal = 0;

        if (line.indexOf("S:") >= 0)
            stateVal = line.substring(line.indexOf("S:") + 2, line.indexOf("S:") + 3).toInt();
        if (line.indexOf("IR:") >= 0)
            irVal = line.substring(line.indexOf("IR:") + 3, line.indexOf("IR:") + 8).toInt();
        if (line.indexOf("C:") >= 0)
            cmdVal = line.substring(line.indexOf("C:") + 2, line.indexOf("C:") + 5).toInt();
        if (line.indexOf("P:") >= 0)
            spdVal = line.substring(line.indexOf("P:") + 2, line.indexOf("P:") + 4).toInt();

        if (WiFi.status() == WL_CONNECTED) {
            HTTPClient http;
            http.begin(googleScriptUrl);
            http.addHeader("Content-Type", "application/json");

            String payload = "{\"state\":" + String(stateVal) +
                             ",\"sensors\":" + String(irVal) +
                             ",\"cmd\":"     + String(cmdVal) +
                             ",\"spd\":"     + String(spdVal) + "}";

            int code = http.POST(payload);
            Serial.println("Sheets Response: " + String(code));
            http.end();
        }
    }
    delay(100);
}