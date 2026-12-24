function angle = flexToAngle(flexRaw)
% FLEXTOANGLE Converts filtered raw ADC values to physical angles

% Safety check: If run manually in the command window without data, use a test array
if nargin < 1
    disp('No input provided. Running test with resting baseline [1600, 1600, 1600, 1200]:');
    flexRaw = [1600, 1600, 1600, 1200];
end

[minVal, maxVal, maxAngle] = calibrateFlex();
angle = zeros(1, 4);

for i = 1:4
    % Linear mapping formula accommodates both increasing and decreasing ADC directions
    ang = (flexRaw(i) - minVal(i)) * (maxAngle(i) / (maxVal(i) - minVal(i)));

    % Clamp the output to ensure it stays strictly between 0 and the specific max angle
    angle(i) = max(0, min(maxAngle(i), ang));
end
end