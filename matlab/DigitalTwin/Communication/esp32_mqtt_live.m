%% esp32_mqtt_live.m
% Live ESP32 sensor stream over MQTT for MATLAB Online.
% Works with ws://broker.emqx.io:8083 (confirmed working on your setup).
% Packet format: millis,f1,f2,f3,f4,ax,ay,az,gx,gy,gz

clear; clc; close all;

topic     = "your_namespace/esp32/sensors";   % must match MQTT_TOPIC in secrets.h
testTopic = "your_namespace/matlab/selftest";

%% 1. Connect (working route first, others as fallback)
routes = {
    "ws://broker.emqx.io",      8083
    "wss://broker.emqx.io",     8084
    "tcp://broker.emqx.io",     1883
};

mq = [];
for i = 1:size(routes,1)
    try
        c = mqttclient(routes{i,1}, Port=routes{i,2}, Timeout=8);
        if c.Connected
            fprintf("OK    %s:%d\n", routes{i,1}, routes{i,2});
            mq = c;
            break
        end
    catch ME
        fprintf("FAIL  %s:%d -> %s\n", routes{i,1}, routes{i,2}, ME.message);
    end
end
if isempty(mq)
    error("No MQTT route worked.");
end

%% 2. Loopback self-test
subscribe(mq, testTopic);
pause(1);
write(mq, testTopic, "hello_from_matlab");
for k = 1:20
    pause(0.25);
    d = read(mq, Topic=testTopic);
    if ~isempty(d)
        disp("Loopback OK, received: " + string(d.Data(end)));
        break
    end
end
unsubscribe(mq, Topic=testTopic);

%% 3. Subscribe to ESP32 and wait for first packet
subscribe(mq, topic);
disp("Subscribed to: " + topic);
disp("Waiting for ESP32 data (15 s)...");

t0 = tic; first = [];
while toc(t0) < 15 && isempty(first)
    first = read(mq, Topic=topic);
    pause(0.2);
end

if isempty(first)
    warning(["No ESP32 packets in 15 s. Check ESP32 Serial Monitor " ...
             "(look for 'connected' and 'SENT:'), same broker and topic."]);
else
    disp("First packet: " + string(first.Data(1)));
end

%% 4. Live plot
N   = 300;                 % samples on screen
buf = nan(N, 11);          % t f1 f2 f3 f4 ax ay az gx gy gz
fig = figure("Name","ESP32 Live Data","Color","w");

subplot(3,1,1);
hFlex = plot(nan(N,4), "LineWidth", 1.2);
title("Flex sensors (ADC)");
legend("F1","F2","F3","F4","Location","eastoutside"); grid on;

subplot(3,1,2);
hAcc = plot(nan(N,3), "LineWidth", 1.2);
title("Accelerometer (m/s^2)");
legend("X","Y","Z","Location","eastoutside"); grid on;

subplot(3,1,3);
hGyr = plot(nan(N,3), "LineWidth", 1.2);
title("Gyroscope (rad/s)");
legend("X","Y","Z","Location","eastoutside"); grid on;

disp("Streaming. Close the figure window or press Ctrl+C to stop.");

dataLog = [];              % full log of all packets (saved at the end)
count = 0; tRate = tic;

try
    while ishandle(fig)
        data = read(mq, Topic=topic);
        if ~isempty(data)
            msgs = string(data.Data);
            for k = 1:numel(msgs)
                p = str2double(strsplit(strtrim(msgs(k)), ","));
                if numel(p) == 11 && all(~isnan(p))
                    buf = [buf(2:end,:); p];     %#ok<AGROW>
                    dataLog(end+1,:) = p;        %#ok<AGROW>
                    count = count + 1;
                end
            end

            for j = 1:4, set(hFlex(j), "YData", buf(:, 1+j)); end
            for j = 1:3, set(hAcc(j),  "YData", buf(:, 5+j)); end
            for j = 1:3, set(hGyr(j),  "YData", buf(:, 8+j)); end
            drawnow limitrate;
        end

        if toc(tRate) > 2
            fprintf("Rate: %.1f packets/s\n", count / toc(tRate));
            count = 0; tRate = tic;
        end
        pause(0.05);
    end
catch ME
    disp("ERROR: " + ME.message);
end

%% 5. Save and clean up
if ~isempty(dataLog)
    T = array2table(dataLog, "VariableNames", ...
        ["t_ms","flex1","flex2","flex3","flex4","ax","ay","az","gx","gy","gz"]);
    writetable(T, "esp32_log.csv");
    disp("Saved " + height(T) + " samples to esp32_log.csv");
end

clear mq
disp("Stopped.");