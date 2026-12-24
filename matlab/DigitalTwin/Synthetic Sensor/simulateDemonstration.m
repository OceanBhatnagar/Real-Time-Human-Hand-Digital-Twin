function demoFiles = simulateDemonstration(numDemos, duration_sec, fs)
    if nargin < 1, numDemos = 3; end
    if nargin < 2, duration_sec = 4; end
    if nargin < 3, fs = 50; end

    % Save directly into the sibling 'Robot Learning' folder if it exists
    scriptDir = fileparts(mfilename('fullpath'));
    targetDir = fullfile(scriptDir, '..', 'Robot Learning');
    if ~isfolder(targetDir)
        targetDir = scriptDir;
    end

    % Clean old demo files so outdated gesture sets don't mix
    oldFiles = dir(fullfile(targetDir, 'sim_demo_*.mat'));
    for k = 1:length(oldFiles)
        delete(fullfile(targetDir, oldFiles(k).name));
    end

    gestures = {'OpenHand', 'Fist', 'Pinch', 'Point', 'Peace', 'Rock', 'HookGrip', 'Wave'};
    demoFiles = {};

    for g = 1:length(gestures)
        currentGesture = gestures{g};
        fprintf('Simulating demonstrations for: %s\n', currentGesture);

        for d = 1:numDemos
            demoData = generateSimulatedDataset(duration_sec, fs);
            N = height(demoData);
            t = demoData.Time;

            % Smooth motion envelope: ramp up (25%), hold (50%), ramp down (25%)
            env = buildEnvelope(N);

            % Target angles [Index(90), Middle(40), Ring(40), Little(60)]
            % and target wrist orientation [Roll, Pitch] in degrees
            rollDeg  = zeros(N, 1);
            pitchDeg = zeros(N, 1);

            switch currentGesture
                case 'OpenHand'
                    targetAngles = [0, 0, 0, 0];

                case 'Fist'
                    targetAngles = [90, 40, 40, 60];

                case 'Pinch'
                    targetAngles = [90, 40, 0, 0];

                case 'Point'
                    targetAngles = [0, 40, 40, 60];

                case 'Peace'
                    targetAngles = [0, 0, 40, 60];

                case 'Rock'
                    targetAngles = [0, 40, 40, 0];

                case 'HookGrip'
                    targetAngles = [45, 25, 25, 35];
                    pitchDeg = -25 * env;

                case 'Wave'
                    targetAngles = [12, 12, 12, 12];
                    pitchDeg = -20 * env;
                    rollDeg  = 30 * env .* sin(2 * pi * 1.2 * t);
            end

            % Apply smooth trajectory + sensor noise (±1.5 deg)
            flexNoise = 1.5 * randn(N, 4);
            demoData.FlexSensors = max(0, (env * targetAngles) + flexNoise);

            % Synthesize matching 6-DoF IMU (Accel + Gyro) from wrist angles
            demoData.IMU = generateOrientedIMU(rollDeg, pitchDeg, fs);
            demoData.Label = repmat(string(currentGesture), N, 1);

            filename = sprintf('sim_demo_%s_%02d.mat', currentGesture, d);
            fullPath = fullfile(targetDir, filename);
            save(fullPath, 'demoData');
            demoFiles{end+1} = fullPath; %#ok<AGROW>
        end
    end
    fprintf('Generated %d files across %d actions in: %s\n', ...
        length(demoFiles), length(gestures), targetDir);
end

%% --- LOCAL SUPPORTING FUNCTIONS ---

function env = buildEnvelope(N)
    nRamp = max(2, round(0.25 * N));
    nHold = max(1, N - 2 * nRamp);
    sUp   = linspace(0, 1, nRamp)';
    sUp   = sUp.^2 .* (3 - 2*sUp);
    sDown = flipud(sUp);
    env   = [sUp; ones(nHold, 1); sDown];
    env   = env(1:N);
end

function dataTable = generateSimulatedDataset(duration_sec, fs)
    numSamples = round(duration_sec * fs);
    timeVector = linspace(0, duration_sec, numSamples)';
    syntheticFlex = zeros(numSamples, 4);
    syntheticIMU  = zeros(numSamples, 6);
    dataTable = table(timeVector, syntheticFlex, syntheticIMU, ...
        'VariableNames', {'Time', 'FlexSensors', 'IMU'});
end

function imuData = generateOrientedIMU(rollDeg, pitchDeg, fs)
    g = 9.81;
    N = length(rollDeg);

    Ax = -g .* sind(pitchDeg) + 0.08 * randn(N, 1);
    Ay =  g .* cosd(pitchDeg) .* sind(rollDeg) + 0.08 * randn(N, 1);
    Az =  g .* cosd(pitchDeg) .* cosd(rollDeg) + 0.08 * randn(N, 1);

    Gx = [0; diff(pitchDeg)] * fs + 0.4 * randn(N, 1);
    Gy = [0; diff(rollDeg)]  * fs + 0.4 * randn(N, 1);
    Gz = 0.4 * randn(N, 1);

    imuData = [Ax, Ay, Az, Gx, Gy, Gz];
end