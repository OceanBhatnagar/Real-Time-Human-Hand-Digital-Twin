function q = updateHandOrientation(hand, q, eulerDeg)
%UPDATEHANDORIENTATION Set the palm orientation inside a configuration vector.
%   q = updateHandOrientation(hand, q, eulerDeg)
%     q        : 1x18 configuration (from setFingerAngles)
%     eulerDeg : [roll pitch yaw] in degrees
%   Returns q with the three palm joints filled in.
q(hand.orientIndex) = deg2rad(eulerDeg(:)');
end