function verifyRobotLearning(actionFilter, totalDuration_sec)
% VERIFYROBOTLEARNING: Plays all actions paced to finish in 1 minute (60s).
% Usage:
%   verifyRobotLearning              -> Plays all 8 actions in 60 seconds total
%   verifyRobotLearning('all', 30)   -> Plays all 8 actions in 30 seconds total
%   verifyRobotLearning('Wave', 10)  -> Plays only 'Wave' in 10 seconds

if nargin < 1 || isempty(actionFilter), actionFilter = 'all'; end
if nargin < 2 || isempty(totalDuration_sec), totalDuration_sec = 60; end

scriptDir = fileparts(mfilename('fullpath'));
handModelDir = fullfile(scriptDir, '..', 'Hand Model');
addpath(handModelDir);

if strcmpi(actionFilter, 'all')
    demoFiles = dir(fullfile(scriptDir, 'sim_demo_*_01.mat'));
else
    demoFiles = dir(fullfile(scriptDir, sprintf('sim_demo_%s_*.mat', actionFilter)));
end

if isempty(demoFiles)
    error('No matching demonstration files found. Run simulateDemonstration() first.');
end

hand = createHandModel();

fig = figure('Name', 'Digital Twin 1-Min Verification', 'Color', 'w', 'WindowStyle', 'docked');
ax = axes('Parent', fig);
lims = [-0.12 0.12 -0.22 0.22 -0.12 0.12];
xlim(ax, lims(1:2)); ylim(ax, lims(3:4)); zlim(ax, lims(5:6));
daspect(ax, [1 1 1]); view(ax, [-25 40]); grid(ax, 'on');
xlabel(ax,'X'); ylabel(ax,'Y'); zlabel(ax,'Z');

drawHand(hand, homeConfiguration(hand.robot), ax);
pause(0.2);

numFiles = length(demoFiles);
actionDuration = totalDuration_sec / numFiles; % e.g., 60s / 8 = 7.5s per action
targetFPS = 15;                                % Smooth rate for MATLAB Online
framesPerAction = max(2, round(actionDuration * targetFPS));

globalStart = tic;
for fIdx = 1:numFiles
    if ~isgraphics(ax), break; end

    load(fullfile(scriptDir, demoFiles(fIdx).name), 'demoData');
    actualLabel = string(demoData.Label(1));
    fprintf('[%d/%d] Playing %s (%.1fs)...\n', fIdx, numFiles, actualLabel, actionDuration);

    % Map demonstration rows evenly to the allocated action duration
    sampleIdx = round(linspace(1, height(demoData), framesPerAction));
    actionStartTime = (fIdx - 1) * actionDuration;

    for k = 1:framesPerAction
        if ~isgraphics(ax), break; end

        targetTime = actionStartTime + (k / framesPerAction) * actionDuration;

        % Drop intermediate frame if browser WebGL lags behind schedule
        if k < framesPerAction && toc(globalStart) > (targetTime + 1/targetFPS)
            continue;
        end

        i = sampleIdx(k);
        rawFlex = demoData.FlexSensors(i, :);
        rawIMU  = demoData.IMU(i, :);

        q = setFingerAngles(hand, rawFlex);

        Ax = rawIMU(1); Ay = rawIMU(2); Az = rawIMU(3);
        roll  = atan2d(Ay, Az);
        pitch = atan2d(-Ax, sqrt(Ay^2 + Az^2));
        q = updateHandOrientation(hand, q, [roll, pitch, 0]);

        drawHand(hand, q, ax);
        title(ax, sprintf('[%d/%d] %s  |  %.1f / %ds', ...
            fIdx, numFiles, actualLabel, min(toc(globalStart), totalDuration_sec), totalDuration_sec), ...
            'Color', [0.2 0.85 1.0], 'FontSize', 14, 'FontWeight', 'bold');
        drawnow;

        % Pace execution to lock total runtime to 60 seconds
        wait = targetTime - toc(globalStart);
        if wait > 0
            pause(wait);
        end
    end
end
fprintf('Completed all %d actions in %.2f seconds.\n', numFiles, toc(globalStart));
end