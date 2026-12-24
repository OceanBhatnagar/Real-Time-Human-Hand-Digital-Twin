function flexAngles = processFlexData(flexRaw)
% PROCESSFLEXDATA Filters raw flex sensor ADC values and converts to angles
% Input: flexRaw (1x4 array of raw ADC values)
% Output: flexAngles (1x4 array of angles in degrees)

% Step 1: Apply exponential moving average (EMA) low-pass filter
filteredRaw = lowpassFilter(flexRaw, 'flex');

% Step 2: Convert the filtered ADC values to angles
flexAngles = flexToAngle(filteredRaw);
end