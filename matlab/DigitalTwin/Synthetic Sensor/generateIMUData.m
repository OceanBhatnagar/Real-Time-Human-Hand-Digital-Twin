function imu = generateIMUData(scenario, duration, fs, accNoise, gyroNoise)
%GENERATEIMUDATA Synthetic MPU6050 data derived from a ground-truth orientation.
%
%   imu = generateIMUData(scenario, duration, fs, accNoise, gyroNoise)
%
%   scenario  : 'still' | 'roll' | 'pitch' | 'yaw' | 'rotate' | 'wave'
%   duration  : seconds                         (default 6)
%   fs        : sampling rate in Hz             (default 100)
%   accNoise  : accelerometer noise std [g]     (default 0.01)
%   gyroNoise : gyroscope noise std [deg/s]     (default 0.3)
%
%   Output struct fields:
%     t      N x 1   time [s]
%     acc    N x 3   [Ax Ay Az] in g
%     gyro   N x 3   [Gx Gy Gz] in deg/s (body frame, includes small bias)
%     euler  N x 3   ground-truth [roll pitch yaw] in degrees
%     fs, scenario
%
%   Model: Euler ZYX (yaw-pitch-roll), body frame. The accelerometer measures
%   gravity only (no linear acceleration), so a level, still sensor reads
%   [0 0 +1] g. Yaw is NOT observable from gravity, so the later orientation
%   estimator will drift in yaw unless a magnetometer is added -- expected
%   behaviour for a real MPU6050 too.

    if nargin < 1 || isempty(scenario),  scenario  = 'rotate'; end
    if nargin < 2 || isempty(duration),  duration  = 6;        end
    if nargin < 3 || isempty(fs),        fs        = 100;      end
    if nargin < 4 || isempty(accNoise),  accNoise  = 0.01;     end
    if nargin < 5 || isempty(gyroNoise), gyroNoise = 0.3;      end

    t = (0:1/fs:duration - 1/fs)';
    N = numel(t);

    % ---- Ground-truth Euler angles (degrees) ----------------------------
    roll = zeros(N,1); pitch = zeros(N,1); yaw = zeros(N,1);

    switch lower(scenario)
        case 'still'
            % level and motionless

        case 'roll'
            roll = 45 * sin(2*pi*t/duration);

        case 'pitch'
            pitch = 30 * sin(2*pi*t/duration);

        case 'yaw'
            yaw = 60 * sin(2*pi*t/duration);

        case 'rotate'
            % Demo 6: roll, then pitch, then yaw, one after another
            seg = duration / 3;
            roll  = 45 * segSine(t, 0*seg, seg);
            pitch = 30 * segSine(t, 1*seg, seg);
            yaw   = 60 * segSine(t, 2*seg, seg);

        case 'wave'
            % Hand waving: roll oscillation with slight pitch coupling
            roll  = 30 * sin(2*pi*1.5*t);
            pitch = 8  * sin(2*pi*1.5*t + pi/2);

        otherwise
            error('generateIMUData:unknownScenario', ...
                  'Unknown scenario "%s".', scenario);
    end

    euler = [roll pitch yaw];
    phi = deg2rad(roll); th = deg2rad(pitch); psi = deg2rad(yaw);

    % ---- Accelerometer: gravity expressed in the body frame (g) ---------
    acc = [-sin(th), ...
            sin(phi).*cos(th), ...
            cos(phi).*cos(th)];

    % ---- Gyroscope: body angular rates from Euler-angle rates (deg/s) ---
    dphi = gradient(phi, 1/fs);
    dth  = gradient(th,  1/fs);
    dpsi = gradient(psi, 1/fs);

    p = dphi - dpsi.*sin(th);
    q = dth.*cos(phi) + dpsi.*sin(phi).*cos(th);
    r = -dth.*sin(phi) + dpsi.*cos(phi).*cos(th);
    gyro = rad2deg([p q r]);

    % ---- Sensor imperfections -------------------------------------------
    gyroBias = [0.5 -0.3 0.2];                 % deg/s, constant bias
    acc  = acc  + accNoise  * randn(N,3);
    gyro = gyro + gyroBias + gyroNoise * randn(N,3);

    imu = struct('t', t, 'acc', acc, 'gyro', gyro, 'euler', euler, ...
                 'fs', fs, 'scenario', scenario);
end


function s = segSine(t, t0, len)
%SEGSINE One full sine period inside [t0, t0+len], zero elsewhere.
    u = (t - t0) / len;
    s = zeros(size(t));
    idx = u >= 0 & u <= 1;
    s(idx) = sin(2*pi*u(idx));
end