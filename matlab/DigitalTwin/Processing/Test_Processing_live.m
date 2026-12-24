%% Test_Processing_Live.m
% Test Processing module using real ESP32 data over MQTT
% Packet format:
% millis,f1,f2,f3,f4,ax,ay,az,gx,gy,gz

clear; clc; close all;

%% MQTT CONFIGURATION
topic = "your_namespace/esp32/sensors";   % must match MQTT_TOPIC in secrets.h

routes = {
    "ws://broker.emqx.io",  8083
    "wss://broker.emqx.io", 8084
    "tcp://broker.emqx.io", 1883
};

mq = [];

for i = 1:size(routes,1)
    try
        c = mqttclient(routes{i,1}, Port=routes{i,2}, Timeout=8);

        if c.Connected
            fprintf("Connected: %s:%d\n", routes{i,1}, routes{i,2});
            mq = c;
            break;
        end
    catch ME
        fprintf("Failed: %s\n", ME.message);
    end
end

if isempty(mq)
    error("MQTT connection failed.");
end

%% SUBSCRIBE
subscribe(mq, topic);
disp("Subscribed to ESP32...");
disp("Waiting for live sensor packets...");

%% WAIT FOR FIRST VALID PACKET
t0 = tic;
packet = [];

while toc(t0) < 15 && isempty(packet)
    d = read(mq, Topic=topic);

    if ~isempty(d)
        msgs = string(d.Data);

        for k = 1:numel(msgs)
            p = str2double(strsplit(strtrim(msgs(k)),","));

            if numel(p) == 11 && all(isfinite(p))
                packet = p;
                break;
            end
        end
    end

    pause(0.1);
end

if isempty(packet)
    clear mq
    error("No valid ESP32 packets received.");
end

disp("Live data received. Starting Processing test.");

%% INITIALIZATION
fig = figure("Name","Live Processing Test", ...
             "Color","w");

flexAngleBuf = nan(200,4);
imuBuf       = nan(200,3);
rawFlexBuf   = nan(200,4);

%% PLOT 1 - PROCESSED FLEX ANGLES
subplot(3,1,1);

hFlexAngle = plot(flexAngleBuf, "LineWidth",1.2);
grid on;
title("Processed Finger Angles");
xlabel("Samples");
ylabel("Angle");
legend("F1","F2","F3","F4");

%% PLOT 2 - IMU ORIENTATION
subplot(3,1,2);

hIMU = plot(imuBuf, "LineWidth",1.2);
grid on;
title("Processed IMU Orientation");
xlabel("Samples");
ylabel("Orientation");
legend("Axis 1","Axis 2","Axis 3");

%% PLOT 3 - RAW FLEX DATA
subplot(3,1,3);

hRawFlex = plot(rawFlexBuf, "LineWidth",1.2);
grid on;
title("Raw Flex Sensor Data");
xlabel("Samples");
ylabel("ADC");
legend("F1","F2","F3","F4");

%% DATA LOG
dataLog = [];
disp("Processing real sensor data. Close the figure to stop.");

try
    while ishandle(fig)

        d = read(mq, Topic=topic);

        if isempty(d)
            pause(0.02);
            continue;
        end

        msgs = string(d.Data);

        for k = 1:numel(msgs)

            p = str2double(strsplit(strtrim(msgs(k)),","));

            % Validate packet
            if numel(p) ~= 11 || any(~isfinite(p))
                continue;
            end

            %% EXTRACT SENSOR DATA
            t_ms = p(1);

            flexRaw = p(2:5);

            accRaw = p(6:8);
            gyroRaw = p(9:11);

            %% PROCESS FLEX DATA
            % Expected:
            % processFlexData(flexRaw) -> 4 finger angles

            flexAngles = processFlexData(flexRaw);

            flexAngles = flexAngles(:).';

            if numel(flexAngles) ~= 4
                error("processFlexData must return 4 finger angles.");
            end

            %% PROCESS IMU DATA
            % Expected:
            % processIMUData(accRaw,gyroRaw) -> 3 orientation values

            orientation = processIMUData(accRaw,gyroRaw);

            orientation = orientation(:).';

            if numel(orientation) ~= 3
                error("processIMUData must return 3 orientation values.");
            end

            %% UPDATE BUFFERS
            rawFlexBuf = [rawFlexBuf(2:end,:); flexRaw];

            flexAngleBuf = [flexAngleBuf(2:end,:); flexAngles];

            imuBuf = [imuBuf(2:end,:); orientation];

            %% UPDATE PLOTS
            for j = 1:4
                set(hFlexAngle(j),"YData",flexAngleBuf(:,j));
                set(hRawFlex(j),"YData",rawFlexBuf(:,j));
            end

            for j = 1:3
                set(hIMU(j),"YData",imuBuf(:,j));
            end

            drawnow limitrate;

            %% LOG DATA
            dataLog(end+1,:) = [t_ms,flexRaw,flexAngles, ...
                                accRaw,gyroRaw,orientation]; %#ok<AGROW>

            %% COMMAND WINDOW OUTPUT
            fprintf("Flex angles: ");
            fprintf("%.2f ",flexAngles);
            fprintf("| Orientation: ");
            fprintf("%.2f ",orientation);
            fprintf("\n");

        end

        pause(0.02);
    end

catch ME
    fprintf("\nProcessing test error:\n%s\n",ME.message);
end

%% SAVE LOG
if ~isempty(dataLog)

    variableNames = { ...
        't_ms', ...
        'flex1_raw','flex2_raw','flex3_raw','flex4_raw', ...
        'flex1_angle','flex2_angle','flex3_angle','flex4_angle', ...
        'ax','ay','az','gx','gy','gz', ...
        'orientation1','orientation2','orientation3'};

    T = array2table(dataLog,"VariableNames",variableNames);

    writetable(T,"live_processing_test.csv");

    fprintf("\nSaved %d processed samples.\n",height(T));
end

%% CLEANUP
unsubscribe(mq,Topic=topic);
clear mq

disp("Live processing test stopped.");
