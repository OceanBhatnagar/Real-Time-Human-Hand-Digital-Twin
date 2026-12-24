function orientation = estimateOrientation(accRaw, gyroRaw)
% ESTIMATEORIENTATION Calculates Roll, Pitch, and Yaw using a complementary filter

persistent roll pitch yaw lastTime

if isempty(roll)
    roll = 0; pitch = 0; yaw = 0;
    lastTime = tic;
end

dt = toc(lastTime);
lastTime = tic;

ax = accRaw(1); 
ay = accRaw(2); 
az = accRaw(3);

% Gyroscope Bias Calibration (based on resting sensor data)
% Subtracting these resting values prevents the angles from drifting
gyroBiasX = -0.140; 
gyroBiasY = 0.018;
gyroBiasZ = 0.012;

% Remove bias and convert from rad/s to deg/s
gx = (gyroRaw(1) - gyroBiasX) * (180/pi); 
gy = (gyroRaw(2) - gyroBiasY) * (180/pi);
gz = (gyroRaw(3) - gyroBiasZ) * (180/pi);

% Calculate angles derived purely from accelerometer
accRoll  = atan2(ay, az) * 180/pi;
accPitch = atan2(-ax, sqrt(ay^2 + az^2)) * 180/pi;

% Apply Complementary Filter
alpha = 0.96; 

roll  = alpha * (roll + gx * dt) + (1 - alpha) * accRoll;
pitch = alpha * (pitch + gy * dt) + (1 - alpha) * accPitch;
yaw   = yaw + gz * dt; 

orientation = [roll, pitch, yaw];
end