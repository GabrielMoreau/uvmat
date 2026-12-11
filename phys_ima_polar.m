
% phys_ima: transform several images in phys coordinates on a common pixel grid
%------------------------------------------------------------------------
% OUTPUT: 
% A_out: cell array of intput images corresponding to the transform of the input images
% Rangx, Rangy; vectors with two elements defining the phys positions of first and last pixels in each direction
%  (the same for all the ouput images)
%
% INPUT:
% A: cell array of input images
% XmlData: cell array of structures defining the calibration parameters for each image
% ZIndex: index of the reference plane used to define the phys position in 3D
% ProjObject: Structure describing the projection grid,
% or a number controling the number of pixels of the new image, default value =1 : same nbre of pixels as the original
function [A_out,radius_shifted,theta_rescaled,Z]=phys_ima_polar(A,XmlData,ZIndex,ProjObject)%A,coord_x,coord_y,CalibIn,SliceIn,ZIndex,origin_xy,radius_offset,angle_offset,angle_scale

radius_shifted=ProjObject.RangeX(1):ProjObject.DX:ProjObject.RangeX(2);
radius_offset=XmlData.TransformInput.PolarReferenceRadius;
radius=radius_shifted+radius_offset;
angle_offset=(pi/180)*XmlData.TransformInput.PolarReferenceAngle;
theta_rescaled=ProjObject.RangeY(1):ProjObject.DY:ProjObject.RangeY(2);
theta=(theta_rescaled+angle_offset)/radius_offset;
if strcmp(XmlData.TransformInput.PolarAngleDirection,'-')
    theta=-theta;
end
[Radius,Theta]=meshgrid(radius,theta);% grid in polar coordinates (theta in radians)
origin_xy= XmlData.TransformInput.PolarCentre;
Xphys=Radius.*cos(Theta)+origin_xy(1);% physical positions defined by the polar mesh
Yphys=Radius.*sin(Theta)+origin_xy(2);


% the image needs to be interpolated to the new coordinates
Z=0; %default
if isfield(XmlData.Slice,'SliceCoord')&& size(XmlData.Slice.SliceCoord,1)>=ZIndex %.Z= index of plane
    SliceCoord=XmlData.Slice.SliceCoord(ZIndex,:);
    Z=SliceCoord(3);
    if isfield(XmlData.Slice, 'SliceAngle') && size(XmlData.Slice.SliceAngle,1)>=ZIndex && ~isequal(XmlData.Slice.SliceAngle(ZIndex,:),[0 0 0])
        norm_plane=angle2normal(Slice.SliceAngle(ZIndex,:));
        Z=Z-(norm_plane(1)*(X-SliceCoord(1))+norm_plane(2)*(Y-SliceCoord(2)))/norm_plane(3);
    end
end
[Npy,Npx]=size(A);
xima=0.5:Npx-0.5;%image coordinates of corners
yima=Npy-0.5:-1:0.5;
[XIMA_init,YIMA_init]=meshgrid(xima,yima);%grid of initial image in px coordinates
[XIMA,YIMA]=px_XYZ(XmlData.GeometryCalib,[],Xphys,Yphys,Z);% image coordinates for each point in the real
testuint8=isa(A,'uint8');
testuint16=isa(A,'uint16');
if ismatrix(A) %(B/W images)
    A_out=interp2(XIMA_init,YIMA_init,double(A),XIMA,YIMA,'nearest');
elseif ndims(A)==3
     A=double(A);
    for icolor=1:size(A,3)
        A_out(:,:,icolor)=interp2(XIMA_init,YIMA_init,A(:,:,icolor),XIMA,YIMA);
    end
end
if testuint8
    A_out=uint8(A_out);
end
if testuint16
    A_out=uint16(A_out);
end


