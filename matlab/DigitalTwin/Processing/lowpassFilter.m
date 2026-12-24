function filteredData = lowpassFilter(rawData, sensorType)
% LOWPASSFILTER Applies a simple EMA filter for live data streams
% Uses a persistent variable to remember the last value across function calls

persistent stateFlex

% Smoothing factor alpha (between 0 and 1)
% Lower alpha = smoother but more lag; Higher alpha = faster but noisier
alpha = 0.2; 

if strcmp(sensorType, 'flex')
    if isempty(stateFlex)
        stateFlex = rawData; % Initialize state on first run
    end
    % EMA equation
    stateFlex = alpha * rawData + (1 - alpha) * stateFlex;
    filteredData = stateFlex;
else
    filteredData = rawData; % Fallback for other sensor types
end
end