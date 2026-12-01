% 'calibrate': general calibration fct called by APPLY in geometry_calib.
%
% OUPUT:
% GeometryCalib: Matlab structure of calibration parameters ready for transfer to the xml file ImaDoc
% ind_max: index of the calibration point with maximum deviation to the calibration result
% ind_removed: indices of the calibration points removed for excess deviation to the calibration result

%INPUT:
% Coord: size(N,5) list of calibration points, Coord(1:N,1,3)= phys coordinates, Coord(1:N,4,5)= image coordinates (in pixels)
% CalibFcn: handle of the calibration function
% est_dist: parameters for the optical distortion:
%         [0;0;0;0;0] by default,[1;0;0;0;0] for quadratic axisymmetric correction, [1;1;0;0;0] for order 4 correction
% Intrinsic: Matlab structure containing intrinsic optical parameters
function [GeometryCalib, ind_max, ind_removed,Xresidue,Yresidue] = calibrate( Coord, CalibFcn, est_dist, Intrinsic)

index=[];
GeometryCalib=[];
ind_max=[];ind_removed=[];

%% apply the calibration by the function CalibFcn
CoordFlip=Coord;
CoordFlip(:,3)=Coord(:,3);% the calibration function assume a z ccordinate along the camera view, opposite to ours
if ~isempty(Coord)
    GeometryCalib=CalibFcn(CoordFlip,est_dist,Intrinsic);
else
    msgbox_uvmat('ERROR','No calibration points, abort')
end
if isempty(GeometryCalib)
    return
end

%% estimate calibration error rms and max
x_ima=Coord(:,4);
y_ima=Coord(:,5);
[Xpoints,Ypoints]=px_XYZ(GeometryCalib,[],Coord(:,1),Coord(:,2),Coord(:,3));
GeometryCalib.ErrorRms(1)=sqrt(mean((Xpoints-x_ima).*(Xpoints-x_ima)));
GeometryCalib.ErrorRms(2)=sqrt(mean((Ypoints-y_ima).*(Ypoints-y_ima)));
[ErrorMax(1),index(1)]=max(abs(Xpoints-x_ima));
[ErrorMax(2),index(2)]=max(abs(Ypoints-y_ima));
[~,ind_dim]=max(ErrorMax);
ind_max=index(ind_dim); % mark the index with maximum deviation

%% detect bad calibration points, marked by indices ind_removed, if the
% difference of actual image coordinates and those given by calibration is
% greater than 2 pixels and greater than 3 rms.
check_x=abs(Xpoints-x_ima)>max(2,3*GeometryCalib.ErrorRms(1));
check_y=abs(Ypoints-y_ima)>max(2,3*GeometryCalib.ErrorRms(2));
ind_removed=find(check_x | check_y);

%% repeat calibration without the excluded points:
if ~isempty(ind_removed)
    Coord(ind_removed,:)=[];
    CoordFlip=Coord;
    CoordFlip(:,3)=Coord(:,3);% the calibration function assume a z ccordinate along the camera view, opposite to ours
    GeometryCalib=feval(CalibFcn,CoordFlip,est_dist,Intrinsic);
    X=Coord(:,1);
    Y=Coord(:,2);
    Z=Coord(:,3);
    x_ima=Coord(:,4);
    y_ima=Coord(:,5);
    [Xpoints,Ypoints]=px_XYZ(GeometryCalib,[],X,Y,Z);
end
Xresidue=Xpoints-x_ima;
Yresidue=Ypoints-y_ima;
GeometryCalib.ErrorRms(1)=sqrt(mean(Xresidue.*Xresidue));
GeometryCalib.ErrorRms(2)=sqrt(mean(Yresidue.*Yresidue));
GeometryCalib.ErrorMax=ErrorMax;

        