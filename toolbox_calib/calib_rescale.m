% 'calib_rescale': determine the calibration parameters with an affine function (rescaling and offset, no rotation)
function GeometryCalib = calib_rescale( Coord, est_dist, Intrinsic)
X=Coord(:,1);
Y=Coord(:,2);% Z not used
x_ima=Coord(:,4);
y_ima=Coord(:,5);
xCenter = mean(X); yCenter = mean(Y);
xScale = std(X,1); yScale = std(Y,1);
x_imaCenter = mean(x_ima); y_imaCenter = mean(y_ima);
x_imaScale = std(x_ima,1); y_imaScale = std(y_ima,1);
% [px]=polyfit(X,x_ima,1);
% [py]=polyfit(Y,y_ima,1);
%coeff=linearfit_2D(coord_x,coord_y,f)
GeometryCalib.CalibrationType='rescale';
GeometryCalib.fx_fy=[px(1) py(1)];%.fx_fy corresponds to pxcm along x and y
GeometryCalib.CoordUnit=[];% default value, to be updated by the calling function
%GeometryCalib.Tx_Ty_Tz=[px(2)/px(1) py(2)/py(1) 1];
GeometryCalib.Tx_Ty_Tz=[xCenter/xScale yCenter/yScale 1];
GeometryCalib.omc=[0 0 0];
