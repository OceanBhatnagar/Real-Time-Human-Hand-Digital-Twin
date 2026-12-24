function flex = generateFlexData(scenario, duration, fs, noiseStd)
%GENERATEFLEXDATA Synthetic 5-channel flex-sensor data (raw ESP32 ADC counts).
%
%   flex = generateFlexData(scenario, duration, fs, noiseStd)
%
%   scenario : 'open' | 'close' | 'individual' | 'fist' | 'grasp' | 'cycle'
%   duration : total time in seconds        (default 6)
%   fs       : sampling rate in Hz          (default 100)
%   noiseStd : ADC noise std dev in counts  (default 8)
%
%   Output struct fields:
%     t        N x 1   time vector [s]
%     raw      N x 5   raw ADC counts, columns = Thumb Index Middle Ring Little
%     bend     N x 5   ground-truth bend 0..1 (0 = straight, 1 = fully bent)
%     names    1 x 5   channel names
%     fs       sampling rate
%     scenario scenario name
%
%   The raw values mimic a 12-bit ESP32 ADC, so the later processing stage
%   (calibration -> normalization -> angle) is identical for real hardware.

    if nargin < 1 || isempty(scenario), scenario = 'cycle'; end
    if nargin < 2 || isempty(duration), duration = 6;       end
    if nargin < 3 || isempty(fs),       fs       = 100;     end
    if nargin < 4 || isempty(noiseStd), noiseStd = 8;       end

    names = {'Thumb','Index','Middle','Ring','Little'};
    nCh   = 5;
    t     = (0:1/fs:duration - 1/fs)';
    N     = numel(t);

    % ---- Per-finger sensor characteristics (raw ADC counts) -------------
    % Straight finger -> flatADC, fully bent -> bentADC.
    % Slightly different per finger, like real flex sensors.
    flatADC = [1100 1200 1150 1180 1250];
    bentADC = [2600 2900 2950 2850 2700];

    % ---- Small per-finger lag (s) so fingers don't move perfectly in sync
    lag = [0.00 0.03 0.05 0.07 0.09];

    % ---- Ground-truth bend profile for each scenario --------------------
    bend = zeros(N, nCh);

    switch lower(scenario)
        case 'open'
            % All fingers ~0 bend (tiny relaxed curl)
            bend(:) = 0.02;

        case 'close'
            % All fingers gradually bend, hold, then stay closed
            tk = [0.00 0.10 0.60 1.00];
            B  = [0 0 0 0 0;
                  0 0 0 0 0;
                  0.9*ones(1,5);
                  0.9*ones(1,5)];
            bend = keyframeBend(t, duration, tk, B, lag);

        case 'individual'
            % Each finger bends and releases in turn; others stay straight
            for k = 1:nCh
                t0 = (k-1) * duration / nCh;
                u  = min(max((t - t0) / (duration / nCh), 0), 1);
                bend(:,k) = sin(pi*u).^2;
            end

        case 'fist'
            % Open -> strong fist (all five ~1) -> hold -> open
            tk = [0.00 0.15 0.40 0.70 0.90 1.00];
            B  = [0 0 0 0 0;
                  0 0 0 0 0;
                  1.0 0.98 1.0 1.0 0.98;
                  1.0 0.98 1.0 1.0 0.98;
                  0 0 0 0 0;
                  0 0 0 0 0];
            bend = keyframeBend(t, duration, tk, B, lag);

        case 'grasp'
            % Coordinated grasp (like holding a ball/cup):
            % thumb partly opposed, index/middle ~65%, ring/little ~55%
            tk = [0.00 0.15 0.45 0.70 0.90 1.00];
            G  = [0.55 0.65 0.68 0.58 0.52];
            B  = [0 0 0 0 0;
                  0 0 0 0 0;
                  G;
                  G;
                  0 0 0 0 0;
                  0 0 0 0 0];
            bend = keyframeBend(t, duration, tk, B, lag);

        case 'cycle'
            % Open -> partial -> closed -> grasp -> open
            % Each stage is held briefly so it is visible in the plot.
            tk = [0.00 0.06 0.18 0.28 0.40 0.50 0.62 0.72 0.86 1.00];
            P  = 0.40 * ones(1,5);
            C  = 0.95 * ones(1,5);
            G  = [0.55 0.65 0.68 0.58 0.52];
            O  = zeros(1,5);
            B  = [O; O; P; P; C; C; G; G; O; O];
            bend = keyframeBend(t, duration, tk, B, lag);

        otherwise
            error('generateFlexData:unknownScenario', ...
                  'Unknown scenario "%s".', scenario);
    end

    bend = min(max(bend, 0), 1);

    % ---- Convert bend -> raw ADC, add noise, quantize -------------------
    raw = flatADC + bend .* (bentADC - flatADC);
    raw = raw + noiseStd * randn(N, nCh);
    raw = round(min(max(raw, 0), 4095));

    flex = struct('t', t, 'raw', raw, 'bend', bend, 'names', {names}, ...
                  'fs', fs, 'scenario', scenario);
end


function bend = keyframeBend(t, duration, tk, B, lag)
%KEYFRAMEBEND Smooth, non-overshooting interpolation of keyframes per finger.
    nCh  = size(B, 2);
    bend = zeros(numel(t), nCh);
    for k = 1:nCh
        tq = min(max(t - lag(k), 0), duration);   % apply finger lag
        bend(:,k) = interp1(tk * duration, B(:,k), tq, 'pchip');
    end
end