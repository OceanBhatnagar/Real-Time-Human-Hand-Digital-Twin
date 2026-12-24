function hand = createHandModel()
%CREATEHANDMODEL Kinematic hand (rigidBodyTree): palm + 4 fingers x 3 joints (no thumb).
%   hand = createHandModel()
%
%   Requires Robotics System Toolbox.
%
%   Coordinate frame (right hand, palm facing DOWN):
%     +Y : along the fingers      +X : toward the little-finger side
%     +Z : out of the back of the hand (fingers curl toward -Z)
%     Origin : centre of the wrist. Units: metres.
%   Every flexion joint rotates about the local -X axis, so a POSITIVE joint
%   angle always means "finger bends toward the palm".
%
%   Output struct:
%     hand.robot        rigidBodyTree (DataFormat 'row', 15 actuated joints)
%     hand.fingerNames  {'Index','Middle','Ring','Little'}
%     hand.jointIndex   4x3 matrix: config-vector index of finger f, joint j
%     hand.orientIndex  1x3 config indices of palm [roll pitch yaw]
%     hand.tipBodies    names of the fingertip bodies
%     hand.geom         geometry used by drawHand (palm size, lengths, radii)

    fingerNames = {'Index','Middle','Ring','Little'};

    % ---- Dimensions (m) --------------------------------------------------
    palmW = 0.085;  palmL = 0.090;  palmT = 0.020;

    % Finger base positions on the palm's far edge, and phalanx lengths
    %                  x       y        L1     L2     L3     radius
    spec.Index  = [ -0.030  palmL    0.040  0.025  0.020  0.0085 ];
    spec.Middle = [ -0.010  palmL    0.045  0.028  0.022  0.0090 ];
    spec.Ring   = [  0.010  palmL    0.042  0.026  0.020  0.0085 ];
    spec.Little = [  0.030  palmL    0.033  0.020  0.018  0.0075 ];

    robot = rigidBodyTree('MaxNumBodies', 40, 'DataFormat', 'row');

    % ---- Palm: yaw -> pitch -> roll chain ---------------------------------
    %   roll axis  = +Y (fingers) -> wrist twist
    %   pitch axis = -X           -> positive pitch tips the fingers DOWN
    %   yaw axis   = +Z           -> sweeps the hand left/right
    yawB = rigidBody('orient_yaw');
    jy   = rigidBodyJoint('Palm_Yaw', 'revolute');
    jy.JointAxis = [0 0 1];
    setFixedTransform(jy, eye(4));
    yawB.Joint = jy;
    addBody(robot, yawB, robot.BaseName);

    pitB = rigidBody('orient_pitch');
    jp   = rigidBodyJoint('Palm_Pitch', 'revolute');
    jp.JointAxis = [-1 0 0];
    setFixedTransform(jp, eye(4));
    pitB.Joint = jp;
    addBody(robot, pitB, 'orient_yaw');

    palm = rigidBody('palm');
    pj   = rigidBodyJoint('Palm_Roll', 'revolute');
    pj.JointAxis = [0 1 0];
    setFixedTransform(pj, eye(4));
    palm.Joint = pj;
    addVisual(palm, 'Box', [palmW palmL palmT], trvec2tform([0 palmL/2 0]));
    addBody(robot, palm, 'orient_pitch');

    % ---- Four fingers ------------------------------------------------------
    nF = numel(fingerNames);
    geom.palm = [palmW palmL palmT];
    geom.L    = zeros(nF,3);
    geom.r    = zeros(nF,1);
    geom.base = zeros(nF,2);          % [x y] of each finger base on the palm
    for k = 1:nF
        name = fingerNames{k};
        s = spec.(name);
        addFinger(robot, name, 'palm', trvec2tform([s(1) s(2) 0]), s(3:5), s(6));
        geom.L(k,:)    = s(3:5);
        geom.r(k)      = s(6);
        geom.base(k,:) = s(1:2);
    end

    % ---- Map (finger, joint) -> index in the configuration vector ---------
    jointIndex  = zeros(nF,3);
    orientIndex = zeros(1,3);          % [roll pitch yaw]
    idx = 0;
    for b = 1:robot.NumBodies
        body = robot.Bodies{b};
        if ~strcmp(body.Joint.Type, 'fixed')
            idx = idx + 1;
            switch body.Joint.Name
                case 'Palm_Roll',  orientIndex(1) = idx;
                case 'Palm_Pitch', orientIndex(2) = idx;
                case 'Palm_Yaw',   orientIndex(3) = idx;
                otherwise
                    tok = regexp(body.Joint.Name, '^(\w+)_J(\d)$', 'tokens', 'once');
                    f = find(strcmp(fingerNames, tok{1}));
                    jointIndex(f, str2double(tok{2})) = idx;
            end
        end
    end

    hand.robot       = robot;
    hand.fingerNames = fingerNames;
    hand.jointIndex  = jointIndex;
    hand.orientIndex = orientIndex;
    hand.tipBodies   = strcat(fingerNames, '_tip');
    hand.geom        = geom;
end

function addFinger(robot, name, parent, baseT, L, radius)
%ADDFINGER Adds 3 revolute phalanges (J1..J3) + a fixed tip body to a parent.
    cylT = @(len) trvec2tform([0 len/2 0]) * axang2tform([1 0 0 -pi/2]);

    segNames = {[name '_prox'], [name '_mid'], [name '_dist']};
    offsets  = {baseT, trvec2tform([0 L(1) 0]), trvec2tform([0 L(2) 0])};

    prev = parent;
    for j = 1:3
        body = rigidBody(segNames{j});
        jnt  = rigidBodyJoint(sprintf('%s_J%d', name, j), 'revolute');
        jnt.JointAxis = [-1 0 0];        % positive angle = flex toward palm
        setFixedTransform(jnt, offsets{j});
        body.Joint = jnt;
        addVisual(body, 'Cylinder', [radius L(j)], cylT(L(j)));
        addBody(robot, body, prev);
        prev = segNames{j};
    end

    tip  = rigidBody([name '_tip']);
    tjnt = rigidBodyJoint([name '_tipJoint'], 'fixed');
    setFixedTransform(tjnt, trvec2tform([0 L(3) 0]));
    tip.Joint = tjnt;
    addVisual(tip, 'Sphere', radius);
    addBody(robot, tip, prev);
end