% TEST_GENERATEFLEXDATA  Visual check of all synthetic flex scenarios.
clear; clc; close all;

scenarios = {'open','close','individual','fist','grasp','cycle'};
duration  = 6;      % seconds
fs        = 100;    % Hz

figure('Name','Synthetic Flex Sensors','Position',[100 100 1200 700]);
for i = 1:numel(scenarios)
    flex = generateFlexData(scenarios{i}, duration, fs);

    subplot(2,3,i);
    plot(flex.t, flex.raw, 'LineWidth', 1);
    title(sprintf('Scenario: %s', scenarios{i}));
    xlabel('Time (s)'); ylabel('Raw ADC count');
    ylim([0 4095]); grid on;
    if i == 1, legend(flex.names, 'Location','best'); end

    fprintf('%-10s  N = %d samples, raw range = [%d, %d]\n', ...
        scenarios{i}, size(flex.raw,1), min(flex.raw(:)), max(flex.raw(:)));
end
sgtitle('Step 1 — Synthetic Flex Sensor Generator');