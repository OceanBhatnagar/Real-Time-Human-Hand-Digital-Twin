function [minVal, maxVal, maxAngle] = calibrateFlex()
% CALIBRATEFLEX Returns calibration limits and target angles for the 4 flex sensors
% Note: Flex 1, 2, 3 values decrease when bent. Flex 4 increases.

% Ideal resting state (0 degrees / fully straight)
minVal = [1600, 1600, 1600, 1200]; 

% Fully bent state ADC values
maxVal = [1400, 1400, 1400, 1400]; 

% Maximum physical angle for each sensor when fully bent
maxAngle = [90, 40, 40, 60];
end