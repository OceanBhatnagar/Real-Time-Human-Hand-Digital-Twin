function [XTrain, YTrain, XTest, YTest] = buildLearningDataset(fs)
% Set default sampling frequency if missing
if nargin < 1, fs = 50; end

% Automatically get the exact folder where this script is saved
scriptDir = fileparts(mfilename('fullpath'));

% Search for the .mat files strictly in that folder
searchPattern = fullfile(scriptDir, 'sim_demo_*.mat');
demoFiles = dir(searchPattern);

if isempty(demoFiles)
    error('No sim_demo_*.mat files found in the directory: %s', scriptDir);
end

disp(['Found ', num2str(length(demoFiles)), ' demonstration files. Processing...']);

allFeatures = [];
allLabels = [];

for i = 1:length(demoFiles)
    % Create the full path to the file so it loads correctly
    filename = fullfile(scriptDir, demoFiles(i).name);
    load(filename, 'demoData');

    % 1. Validation: Interpolate Missing Values
    if sum(isnan(demoData.FlexSensors), 'all') > 0
        demoData.FlexSensors = fillmissing(demoData.FlexSensors, 'linear');
    end
    if sum(isnan(demoData.IMU), 'all') > 0
        demoData.IMU = fillmissing(demoData.IMU, 'linear');
    end

    % 2. Apply Lowpass Filtering
    cutoff_Hz = 5; 
    for c = 1:size(demoData.FlexSensors, 2)
        demoData.FlexSensors(:,c) = localLowpass(demoData.FlexSensors(:,c), fs, cutoff_Hz);
    end
    for c = 1:size(demoData.IMU, 2)
        demoData.IMU(:,c) = localLowpass(demoData.IMU(:,c), fs, cutoff_Hz);
    end

    % 3. Extract Features and Labels
    features = [demoData.FlexSensors, demoData.IMU]; % 4 Flex + 6 IMU = 10 features
    labels = demoData.Label;

    allFeatures = [allFeatures; features];
    allLabels = [allLabels; labels];
end

% Normalize Features (Z-score)
mu = mean(allFeatures);
sigma = std(allFeatures);
sigma(sigma == 0) = 1; % Prevent division by zero

normalizedFeatures = (allFeatures - mu) ./ sigma;

% Save parameters to the same folder
save(fullfile(scriptDir, 'sim_normalization_params.mat'), 'mu', 'sigma');
disp('Normalization parameters saved to sim_normalization_params.mat');

% Train/Test Split (80% Train, 20% Test)
numSamples = size(normalizedFeatures, 1);
idx = randperm(numSamples);
splitPoint = floor(0.8 * numSamples);

XTrain = normalizedFeatures(idx(1:splitPoint), :);
YTrain = allLabels(idx(1:splitPoint), :);

XTest = normalizedFeatures(idx(splitPoint+1:end), :);
YTest = allLabels(idx(splitPoint+1:end), :);

save(fullfile(scriptDir, 'Simulated_RobotLearningDataset.mat'), 'XTrain', 'YTrain', 'XTest', 'YTest');
fprintf('Successfully built dataset:\n - Training samples: %d\n - Testing samples: %d\n', ...
    size(XTrain,1), size(XTest,1));
end

%% --- LOCAL SUPPORTING FUNCTION ---

function filteredData = localLowpass(data, fs, cutoff)
% Simple first-order lowpass filter. 
% Embedded locally so you don't need the Signal Processing Toolbox or external files.
rc = 1 / (2 * pi * cutoff);
dt = 1 / fs;
alpha = dt / (rc + dt);

filteredData = zeros(size(data));
filteredData(1) = data(1);
for i = 2:length(data)
    filteredData(i) = alpha * data(i) + (1 - alpha) * filteredData(i-1);
end
end