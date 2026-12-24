% TEST_GENERATEIMUDATA  Visual check of synthetic MPU6050 scenarios.
clear; clc; close all;

scenarios = {'still','rotate','wave'};
duration  = 6;
fs        = 100;

figure('Name','Synthetic MPU6050','Position',[100 100 1200 750]);
for i = 1:numel(scenarios)
    imu = generateIMUData(scenarios{i}, duration, fs);

    subplot(3, numel(scenarios), i);
    plot(imu.t, imu.euler, 'LineWidth', 1.2); grid on;
    title(sprintf('%s: true orientation', scenarios{i}));
    ylabel('deg'); if i == 1, legend('Roll','Pitch','Yaw'); end

    subplot(3, numel(scenarios), numel(scenarios) + i);
    plot(imu.t, imu.acc, 'LineWidth', 0.8); grid on;
    ylabel('Accel (g)'); ylim([-1.3 1.3]);
    if i == 1, legend('Ax','Ay','Az'); end

    subplot(3, numel(scenarios), 2*numel(scenarios) + i);
    plot(imu.t, imu.gyro, 'LineWidth', 0.8); grid on;
    ylabel('Gyro (deg/s)'); xlabel('Time (s)');
    if i == 1, legend('Gx','Gy','Gz'); end
end
sgtitle('Step 2 — Synthetic MPU6050 Generator');