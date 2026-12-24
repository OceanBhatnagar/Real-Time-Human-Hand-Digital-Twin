function drawHand(hand, q, ax)
%DRAWHAND Fast renderer styled like the rigidBodyTree figure (no thumb).
%   drawHand(hand, q, ax)
%   Dark scene, translucent palm, metacarpal bones, wrist ball, forearm with
%   two bones, light phalanges with orange box outlines, cyan joint spheres
%   and a coordinate triad on the palm. Objects are created once; only vertex
%   data is updated each frame (much faster than show() in MATLAB Online).

    H = getappdata(ax, 'handPlot');
    if isempty(H) || ~isgraphics(H.palm)
        H = createPlot(hand, ax);
        setappdata(ax, 'handPlot', H);
    end

    % ---- Palm frame --------------------------------------------------------
    Tp = getTransform(hand.robot, q, 'palm');
    Rp = Tp(1:3,1:3);  op = Tp(1:3,4);

    set(H.palm, 'Vertices', (Rp * H.V' + op)');

    wc = Rp * H.wristC + op;
    set(H.wrist, 'XData', H.wr*H.sx + wc(1), ...
                 'YData', H.wr*H.sy + wc(2), ...
                 'ZData', H.wr*H.sz + wc(3));

    for a = 1:3
        e = zeros(3,1);  e(a) = 0.035;
        p2 = Rp * e + op;
        set(H.tri(a), 'XData', [op(1) p2(1)], 'YData', [op(2) p2(2)], 'ZData', [op(3) p2(3)]);
    end

    % ---- Fingers -----------------------------------------------------------
    for f = 1:numel(hand.fingerNames)
        % Metacarpal bone (fixed in the palm frame)
        P = Rp * H.mc{f} + op;
        set(H.meta(f), 'XData', reshape(P(1,:), H.cylSize), ...
                       'YData', reshape(P(2,:), H.cylSize), ...
                       'ZData', reshape(P(3,:), H.cylSize));

        n = hand.fingerNames{f};
        names = {[n '_prox'], [n '_mid'], [n '_dist'], [n '_tip']};
        R = cell(1,4);  O = zeros(3,4);
        for k = 1:4
            Tk = getTransform(hand.robot, q, names{k});
            R{k} = Tk(1:3,1:3);
            O(:,k) = Tk(1:3,4);
        end
        r = hand.geom.r(f);

        for j = 1:3
            L = hand.geom.L(f,j);

            % Phalanx cylinder
            Ps = [r*H.Pu(1,:); L*H.Pu(2,:); r*H.Pu(3,:)];
            P  = R{j} * Ps + O(:,j);
            set(H.cyl(f,j), 'XData', reshape(P(1,:), H.cylSize), ...
                            'YData', reshape(P(2,:), H.cylSize), ...
                            'ZData', reshape(P(3,:), H.cylSize));

            % Orange outline box
            Bs = H.Bu .* [0.75*r, L, 0.75*r];
            set(H.box(f,j), 'Vertices', (R{j} * Bs' + O(:,j))');
        end

        % Joint / fingertip spheres
        for k = 1:4
            rs = 1.15*r;
            set(H.sph(f,k), 'XData', rs*H.sx + O(1,k), ...
                            'YData', rs*H.sy + O(2,k), ...
                            'ZData', rs*H.sz + O(3,k));
        end
    end
end

function H = createPlot(hand, ax)
    nSides = 14;     % cylinder smoothness
    nSph   = 10;     % sphere smoothness (mesh look like the reference figure)

    bg      = [0.04 0.06 0.10];
    bone    = [0.86 0.89 0.95];
    boneEdg = [0.62 0.68 0.80];
    cyanF   = [0.15 0.85 0.95];
    cyanE   = [0.75 1.00 1.00];
    orange  = [1.00 0.60 0.10];

    % ---- Scene styling -----------------------------------------------------
    fg = ancestor(ax, 'figure');
    set(fg, 'Color', bg);
    set(ax, 'Color', bg, 'XColor', [0.75 0.8 0.9], 'YColor', [0.75 0.8 0.9], ...
            'ZColor', [0.75 0.8 0.9], 'GridColor', [0.8 0.85 1], 'GridAlpha', 0.2);

    % ---- Unit shapes -------------------------------------------------------
    th = linspace(0, 2*pi, nSides+1);
    Xc = [cos(th); cos(th)];
    Yc = [zeros(1,nSides+1); ones(1,nSides+1)];
    Zc = [sin(th); sin(th)];
    H.cylSize = size(Xc);
    H.Pu = [Xc(:)'; Yc(:)'; Zc(:)'];
    [H.sx, H.sy, H.sz] = sphere(nSph);

    % Unit box: x,z in [-1 1], y in [0 1]
    H.Bu = [-1 0 -1;  1 0 -1;  1 1 -1; -1 1 -1; -1 0 1;  1 0 1;  1 1 1; -1 1 1];
    Fb = [1 2 3 4; 5 6 7 8; 1 2 6 5; 2 3 7 6; 3 4 8 7; 4 1 5 8];

    % ---- Palm box (translucent blue) --------------------------------------
    pw = hand.geom.palm(1)/2;  pl = hand.geom.palm(2);  pt = hand.geom.palm(3)/2;
    H.V = [-pw 0 -pt;  pw 0 -pt;  pw pl -pt; -pw pl -pt; ...
           -pw 0  pt;  pw 0  pt;  pw pl  pt; -pw pl  pt];

    hold(ax, 'on');
    H.palm = patch('Parent', ax, 'Vertices', H.V, 'Faces', Fb, ...
                   'FaceColor', [0.25 0.45 0.85], 'FaceAlpha', 0.25, ...
                   'EdgeColor', [0.6 0.75 1.0], 'LineWidth', 1);

    % ---- Wrist ball --------------------------------------------------------
    H.wr = 0.024;  H.wristC = [0; 0.008; 0];
    H.wrist = surf(ax, H.sx, H.sy, H.sz, 'FaceColor', cyanF, 'FaceAlpha', 0.55, ...
                   'EdgeColor', cyanE, 'EdgeAlpha', 0.35, 'LineWidth', 0.3);

    % ---- Forearm (fixed in world): translucent cylinder + two bones --------
    fl = 0.20;
    surf(ax, 0.034*Xc, -fl*Yc, 0.034*Zc, 'FaceColor', [0.55 0.7 1.0], ...
         'FaceAlpha', 0.15, 'EdgeColor', [0.8 0.9 1.0], 'EdgeAlpha', 0.35);
    for sx = [-0.013 0.013]
        surf(ax, sx + 0.0065*Xc, -fl*Yc, 0.0065*Zc, 'FaceColor', bone, ...
             'FaceAlpha', 0.95, 'EdgeColor', boneEdg, 'EdgeAlpha', 0.4, ...
             'FaceLighting', 'gouraud');
    end

    % ---- Metacarpal bones (palm frame): wrist -> each finger base ----------
    nF = numel(hand.fingerNames);
    H.meta = gobjects(1,nF);
    H.mc   = cell(1,nF);
    A = [0; 0.012; 0];
    for f = 1:nF
        B = [hand.geom.base(f,1); hand.geom.base(f,2); 0];
        d = (B - A) / norm(B - A);
        u = cross(d, [0;0;1]);  u = u / norm(u);
        v = cross(d, u);
        rm = 0.0055;
        pts = zeros(3, numel(Xc));
        c = 0;
        for jj = 1:2                      % jj = 1 -> at A, jj = 2 -> at B
            for ii = 1:nSides+1
                c = c + 1;
                base = A + (jj-1)*(B-A);
                pts(:,c) = base + rm*(cos(th(ii))*u + sin(th(ii))*v);
            end
        end
        % reorder to match surf size [2 x (nSides+1)] (column-major of Xc)
        P2 = zeros(3, numel(Xc));
        for ii = 1:nSides+1
            P2(:, 2*ii-1) = pts(:, ii);
            P2(:, 2*ii)   = pts(:, nSides+1+ii);
        end
        H.mc{f} = P2;
        H.meta(f) = surf(ax, reshape(P2(1,:),H.cylSize), reshape(P2(2,:),H.cylSize), ...
                         reshape(P2(3,:),H.cylSize), 'FaceColor', bone, 'FaceAlpha', 0.9, ...
                         'EdgeColor', boneEdg, 'EdgeAlpha', 0.4, 'FaceLighting', 'gouraud');
    end

    % ---- Finger phalanges, outlines, joint spheres -------------------------
    H.cyl = gobjects(nF,3);
    H.box = gobjects(nF,3);
    H.sph = gobjects(nF,4);
    for f = 1:nF
        for j = 1:3
            H.cyl(f,j) = surf(ax, Xc, Yc, Zc, 'FaceColor', bone, 'FaceAlpha', 0.95, ...
                'EdgeColor', boneEdg, 'EdgeAlpha', 0.4, 'FaceLighting', 'gouraud');
            H.box(f,j) = patch('Parent', ax, 'Vertices', H.Bu, 'Faces', Fb, ...
                'FaceColor', 'none', 'EdgeColor', orange, 'LineWidth', 1.3);
        end
        for k = 1:4
            H.sph(f,k) = surf(ax, H.sx, H.sy, H.sz, 'FaceColor', cyanF, 'FaceAlpha', 0.7, ...
                'EdgeColor', cyanE, 'EdgeAlpha', 0.35, 'LineWidth', 0.3);
        end
    end

    % ---- Coordinate triad on the palm (x red, y green, z blue) -------------
    cols = [1 0.2 0.2; 0.2 1 0.2; 0.3 0.5 1];
    for a = 1:3
        H.tri(a) = plot3(ax, [0 0], [0 0], [0 0], '-', 'Color', cols(a,:), 'LineWidth', 2.5);
    end
    hold(ax, 'off');

    light('Parent', ax, 'Style', 'infinite', 'Position', [ 0.5 -1.0 1.0], 'Color', [1 1 1]);
    light('Parent', ax, 'Style', 'infinite', 'Position', [-1.0  0.5 0.6], 'Color', [0.45 0.45 0.55]);
end