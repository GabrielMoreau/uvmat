function [GeometryCalib, errormsg] = calib_3D_extrinsic( Coord, est_dist, Intrinsic)
%------------------------------------------------------------------------

%------------------------------------------------------------------
errormsg='';
path_uvmat=which('geometry_calib');% check the path detected for source file uvmat
path_UVMAT=fileparts(path_uvmat); %path to UVMAT
x_1=double(Coord(:,4:5)');%image coordinates
X_1=double(Coord(:,1:3)');% phys coordinates
huvmat=findobj(allchild(0),'Tag','uvmat');
hhuvmat=guidata(huvmat);
if ~strcmp(get(hhuvmat.Scalar,'Visible'),'on')
    msgbox_uvmat('ERROR','An image needs to be opened in uvmat for calibration')
    return
end
ny=str2double(get(hhuvmat.num_Npy,'String'));
x_1(2,:)=ny-x_1(2,:);%reverse the y image coordinates
%n_ima=1;
GeometryCalib.CalibrationType='3D_extrinsic';
fx=Intrinsic.fx;
fy=Intrinsic.fy;
Cx=Intrinsic.Cx;
Cy=Intrinsic.Cy;
kc=Intrinsic.kc;
if isempty(fx)
    errormsg='focal length fx needs to be introduced';
elseif isempty(fy)
    errormsg='focal length fy needs to be introduced';
elseif isempty(Cx)
    errormsg='shift Cx to image centre needs to be introduced';
elseif isempty(Cy)
    errormsg='shift Cy to image centre needs to be introduced';
end
if ~isempty(errormsg)
    GeometryCalib=[];
    msgbox_uvmat('ERROR',errormsg)
    return
end
GeometryCalib.fx_fy(1)=fx;
GeometryCalib.fx_fy(2)=fy;
GeometryCalib.Cx_Cy(1)=Cx;
GeometryCalib.Cx_Cy(2)=Cy;
GeometryCalib.kc=kc;
fct_path=fullfile(path_UVMAT,'toolbox_calib');
addpath(fct_path)
GeometryCalib.Cx_Cy(2)=ny-GeometryCalib.Cx_Cy(2);%reverse Cx_Cy(2) for calibration (inversion of px ordinate)
kc=zeros(1,5);
kc(1:numel(GeometryCalib.kc))=GeometryCalib.kc;
[omc,Tc1,Rc1,H,x,ex,JJ] = compute_extrinsic(x_1,X_1,...
    (GeometryCalib.fx_fy)',GeometryCalib.Cx_Cy',kc);
rmpath(fct_path);
GeometryCalib.CoordUnit='';% default value, to be updated by the calling function
GeometryCalib.Tx_Ty_Tz=Tc1';
%inversion of z axis
GeometryCalib.R=Rc1;
GeometryCalib.R(2,1:3)=-GeometryCalib.R(2,1:3);%inversion of the y image coordinate
GeometryCalib.Tx_Ty_Tz(2)=-GeometryCalib.Tx_Ty_Tz(2);%inversion of the y image coordinate
GeometryCalib.Cx_Cy(2)=ny-GeometryCalib.Cx_Cy(2);%inversion of the y image coordinate
GeometryCalib.omc=(180/pi)*omc';
