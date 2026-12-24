function q = setFingerAngles(hand, angles)
%SETFINGERANGLES Build a rigidBodyTree configuration from ONE frame of angles (deg).
%   angles : 4x3 (fingers x J1..J3)  - Index, Middle, Ring, Little
%            5x3 (Thumb first; thumb row is dropped)
%            1x4 / 1x5 base angles   (J2 = 0.8*J1, J3 = 0.6*J1; thumb dropped)
%   q      : 1x15 configuration row vector for the 4-finger model.

nF = size(hand.jointIndex, 1);                 % fingers in the model (4)
sz = size(angles);

if isequal(sz, [5 3])
    A = angles(2:5, :);                        % drop thumb
elseif isequal(sz, [nF 3])
    A = angles;
elseif numel(angles) == 5
    a = angles(2:5);  a = a(:);                % drop thumb
    A = [a, 0.8*a, 0.6*a];
elseif numel(angles) == nF
    a = angles(:);
    A = [a, 0.8*a, 0.6*a];
else
    error('setFingerAngles:size', ...
        'Provide 4x3, 5x3, 1x4 or 1x5 angles; got %s.', mat2str(sz));
end

q = homeConfiguration(hand.robot);
q(hand.jointIndex) = deg2rad(A);
end