%% Test_HandModel.m  (Standalone: hand model driven by its OWN values)
% No sensors, no MQTT, no Processing. The values below have the same format
% as the Processing output:
%     angles : N x 4 x 3  finger joint angles [deg]   (like pf.angles, no thumb)
%     euler  : N x 3      palm [roll pitch yaw] [deg] (like pi.euler)
%     t      : N x 1      time [s]
% Everything (demo values, figure, playback) lives in this file.
% Close the figure to stop.
clear; clc;
delete(findall(0,'Type','figure'));

repeatForever = true;
fs = 100;

try
    disp('Building hand model...');
    hand = createHandModel();

    disp('Generating hand demo values...');
    d = handDemoData(fs);
    fprintf('  angles %s, euler %s, %.1f s\n', mat2str(size(d.angles)), ...
            mat2str(size(d.euler)), d.t(end));

    scene = makeScene(hand);
    disp('Running. Close the figure to stop.');

    while isgraphics(scene.ax)
        playSeries(hand, scene, d.angles, d.euler, d.t, 'Hand model demo (own values)');
        if ~repeatForever, break; end
    end
catch ME
    fprintf('\nFAILED: %s\n', ME.message);
    if ~isempty(ME.stack)
        fprintf('At: %s, line %d\n', ME.stack(1).name, ME.stack(1).line);
    end
end
disp('Hand model test complete.');

%% ======================= LOCAL FUNCTIONS =================================

function d = handDemoData(fs)
% Hand model's own pose values, shaped like Processing output.
    keys = [ ...
    %   idx mid ring lit | roll pitch yaw
         0   0   0   0      0     0     0;    % Open
         0  85  85  85      0     0     0;    % Point
         0   0  85  85      0     0     0;    % Peace
        85  85  85  85      0     0     0;    % Fist
         0  85  85   0      0     0     0;    % Rock
         0   0   0   0     30   -20    45;    % Tilted open
        10  10  10  10    -25    15   -35];   % Wave

    tMove = 1.2;   tHold = 0.8;
    t = [];  F = [];
    cur = keys(1,:);
    t0 = 0;
    for k = 1:size(keys,1)
        n = round(tMove*fs);                          % blend cur -> key
        s = (1:n)'/n;  s = s.^2 .* (3 - 2*s);         % smoothstep
        F = [F; cur + s.*(keys(k,:) - cur)];          %#ok<AGROW>
        t = [t; t0 + (1:n)'/fs];                      %#ok<AGROW>
        t0 = t(end);

        n = round(tHold*fs);                          % hold
        F = [F; repmat(keys(k,:), n, 1)];             %#ok<AGROW>
        t = [t; t0 + (1:n)'/fs];                      %#ok<AGROW>
        t0 = t(end);
        cur = keys(k,:);
    end

    base = F(:,1:4);
    d.t      = t - t(1);
    d.angles = cat(3, base, 0.8*base, 0.6*base);      % N x 4 x 3
    d.euler  = F(:,5:7);                              % N x 3
end

function scene = makeScene(hand)
% Docked figure + axes (MATLAB Online safe).
    fig = figure('Name','Hand Model (Standalone)','Color','w','WindowStyle','docked');
    ax  = axes('Parent', fig);

    lims = [-0.12 0.12 -0.22 0.22 -0.12 0.12];
    xlim(ax, lims(1:2));  ylim(ax, lims(3:4));  zlim(ax, lims(5:6));
    daspect(ax, [1 1 1]);  view(ax, [-25 40]);  grid(ax, 'on');
    xlabel(ax,'X'); ylabel(ax,'Y'); zlabel(ax,'Z');

    drawHand(hand, homeConfiguration(hand.robot), ax);
    title(ax, 'Kinematic Hand Model', 'Color', [0.9 0.93 1]);
    pause(0.2);                                       % let the browser create the figure

    scene.fig = fig;
    scene.ax  = ax;
end

function playSeries(hand, scene, angles, euler, t, ttl)
% Play N x 4 x 3 angles + N x 3 euler paced to t, drawn at ~12 fps.
    fps = 12;
    N   = size(angles, 1);
    T   = max(t(end) - t(1), eps);
    idx = round(linspace(1, N, max(2, round(T*fps))));
    target = t(idx) - t(1);

    tic;
    for k = 1:numel(idx)
        if ~isgraphics(scene.ax), return; end
        i = idx(k);

        q = setFingerAngles(hand, reshape(angles(i,:,:), [], 3));   % 4 x 3
        q = updateHandOrientation(hand, q, euler(i,:));
        drawHand(hand, q, scene.ax);
        title(scene.ax, ttl, 'Color', [0.9 0.93 1]);
        drawnow;

        wait = target(k) - toc;
        if wait > 0, pause(wait); end
    end
end