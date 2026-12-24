function orientation = processIMUData(accRaw, gyroRaw)
% PROCESSIMUDATA Processes IMU arrays to compute 3D orientation
% Inputs: accRaw (1x3 m/s^2), gyroRaw (1x3 rad/s)
% Output: orientation [roll, pitch, yaw] in degrees

orientation = estimateOrientation(accRaw, gyroRaw);
end