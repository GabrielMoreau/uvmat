% This script reads the positions of the reference points recorded in each
% camera view PCO1 and 2 at 4 target grid positions z=0,-1.5,-2.5,-3.5.
% It then convert them to phys position using the 3D calibration and the Z
% positions of the planes. It finally produces synthetic displacement
% vector fields in image coordinates prepared to feed the stereo
% reconstruction civ2vel3c: with this input this function should provide velocity fields
% uniform with value 1 acroos the planes (W=1).
clear all

RootPath='/.fsnet/project/coriolis/2026/26STAIRWAY_B/0_REF_FILES/CALIB_STEREO_28-10-26';
OutputPath='/.fsnet/project/coriolis/2026/26STAIRWAY_B/0_REF_FILES/SYNTHETIC_VEL';

%% Prepare fake PIV data for purely transveres displacements
Data.ListGlobalAttribute={'Conventions','Program','CivStage','Time','Dt'};% global attributes to be stored in the output file to document the process
Data.Conventions='uvmat/civdata/compress';% states the conventions used for the description of field variables and attributes
Data.Program=mfilename;
Data.CivStage=1;% assume civ1
Data.Time=0;
Data.Dt=1;
inv_scale_factor=1000;% precison of storage 1/1000 pixel
    Data.ListVarName={'X','Y','U','V','C','FF'};%  cell array containing the names of the fields to record
    Data.VarDimName={'nb_vec','nb_vec','nb_vec','nb_vec','nb_vec','nb_vec'};
    Data.VarAttribute{1}.Role='coord_x';
    Data.VarAttribute{1}.scale_factor=1;% allow reading as double real
    Data.VarAttribute{2}.Role='coord_y';
    Data.VarAttribute{2}.scale_factor=1;% allow reading as double real
    Data.VarAttribute{3}.Role='vector_x';
%     Data.VarAttribute{3}.scale_factor=1/inv_scale_factor;
    Data.VarAttribute{4}.Role='vector_y';
%     Data.VarAttribute{4}.scale_factor=1/inv_scale_factor;
    Data.VarAttribute{5}.Role='ancillary';
    Data.VarAttribute{5}.scale_factor=1/100;%scla factor for correlation
    Data.VarAttribute{6}.Role='errorflag';

%% get grid positions on PCO1 at different Z
Cam='PCO1';
Data_0=xml2struct(fullfile(RootPath,Cam,'Calib_precision_28_10_0mm~.xml'));
Data_15=xml2struct(fullfile(RootPath,Cam,'Calib_precision_28_10_15mm~.xml'));
Data_25=xml2struct(fullfile(RootPath,Cam,'Calib_precision_28_10_25mm~.xml'));
Data_35=xml2struct(fullfile(RootPath,Cam,'Calib_precision_28_10_35mm~.xml'));

CoordImages_PCO1_0=Data_0.GeometryCalib.SourceCalib.PointCoord(:,4:5);% image coordinates for the four reference grids
CoordImages_PCO1_15=Data_15.GeometryCalib.SourceCalib.PointCoord(:,4:5);
CoordImages_PCO1_25=Data_25.GeometryCalib.SourceCalib.PointCoord(:,4:5);
CoordImages_PCO1_35=Data_35.GeometryCalib.SourceCalib.PointCoord(:,4:5);

%% First fake field, at Z=-0.75 PCO1
Data.Dt=1.5;
Data.X=uint16(0.5*(CoordImages_PCO1_0(:,1)+CoordImages_PCO1_15(:,1)));
Data.U=(CoordImages_PCO1_0(:,1)-CoordImages_PCO1_15(:,1));
Data.Y=uint16(0.5*(CoordImages_PCO1_0(:,2)+CoordImages_PCO1_15(:,2)));
Data.V=(CoordImages_PCO1_0(:,2)-CoordImages_PCO1_15(:,2));
Data.C=100*ones(size(Data.U));
Data.FF=zeros(size(Data.U));
OutputFile=fullfile(OutputPath,[Cam '.civ'], 'im_1.nc');
errormsg=struct2nc(OutputFile,Data);
if isempty(errormsg)
    disp([OutputFile ' written'])
else
    disp(errormsg)
end

%% Second fake field, at Z=-2 PCO1
Data.Dt=1;
Data.X=uint16(0.5*(CoordImages_PCO1_15(:,1)+CoordImages_PCO1_25(:,1)));
Data.U=(CoordImages_PCO1_15(:,1)-CoordImages_PCO1_25(:,1));%should be equal to 1 after stereo combination
Data.Y=uint16(0.5*(CoordImages_PCO1_15(:,2)+CoordImages_PCO1_25(:,2)));
Data.V=(CoordImages_PCO1_15(:,2)-CoordImages_PCO1_25(:,2));%should be equal to 1 after stereo combination
Data.C=100*ones(size(Data.U));
Data.FF=zeros(size(Data.U));
OutputFile=fullfile(OutputPath,[Cam '.civ'], 'im_2.nc');
errormsg=struct2nc(OutputFile,Data);
if isempty(errormsg)
    disp([OutputFile ' written'])
else
    disp(errormsg)
end

%% Thirdfake field, at Z=-3 PCO1
Data.Dt=1;
Data.X=uint16(0.5*(CoordImages_PCO1_25(:,1)+CoordImages_PCO1_35(:,1)));
Data.U=(CoordImages_PCO1_25(:,1)-CoordImages_PCO1_35(:,1));%should be equal to 1 after stereo combination
Data.Y=uint16(0.5*(CoordImages_PCO1_25(:,2)+CoordImages_PCO1_35(:,2)));
Data.V=(CoordImages_PCO1_25(:,2)-CoordImages_PCO1_35(:,2));%should be equal to 1 after stereo combination
Data.C=100*ones(size(Data.U));
Data.FF=zeros(size(Data.U));
OutputFile=fullfile(OutputPath,[Cam '.civ'], 'im_3.nc');
errormsg=struct2nc(OutputFile,Data);
if isempty(errormsg)
    disp([OutputFile ' written'])
else
    disp(errormsg)
end

%% Save the calibration param for PCO1
Calib_PCO1=Data_0.GeometryCalib;


%% get grid positions on PCO2 at different Z
Cam='PCO2';
Data_0=xml2struct(fullfile(RootPath,Cam,'Calib_precision_28_10_0mm~.xml'));
Data_15=xml2struct(fullfile(RootPath,Cam,'Calib_precision_28_10_15mm~.xml'));
Data_25=xml2struct(fullfile(RootPath,Cam,'Calib_precision_28_10_25mm~.xml'));
Data_35=xml2struct(fullfile(RootPath,Cam,'Calib_precision_28_10_35mm~.xml'));

CoordImages_PCO2_0=Data_0.GeometryCalib.SourceCalib.PointCoord(:,4:5);% image coordinates for the four reference grids
CoordImages_PCO2_15=Data_15.GeometryCalib.SourceCalib.PointCoord(:,4:5);
CoordImages_PCO2_25=Data_25.GeometryCalib.SourceCalib.PointCoord(:,4:5);
CoordImages_PCO2_35=Data_35.GeometryCalib.SourceCalib.PointCoord(:,4:5);

%% First fake field, at Z=-0.75 PCO2
Data.Dt=1.5;
Data.X=uint16(0.5*(CoordImages_PCO2_0(:,1)+CoordImages_PCO2_15(:,1)));
Data.U=(CoordImages_PCO2_0(:,1)-CoordImages_PCO2_15(:,1));%should be equal to 1 after stereo combination
Data.Y=uint16(0.5*(CoordImages_PCO2_0(:,2)+CoordImages_PCO2_15(:,2)));
Data.V=(CoordImages_PCO2_0(:,2)-CoordImages_PCO2_15(:,2));%should be equal to 1 after stereo combination
Data.C=100*ones(size(Data.U));
Data.FF=zeros(size(Data.U));
OutputFile=fullfile(OutputPath,[Cam '.civ'], 'im_1.nc');
errormsg=struct2nc(OutputFile,Data);
if isempty(errormsg)
    disp([OutputFile ' written'])
else
    disp(errormsg)
end

%% Second fake field, at Z=-2 PCO2
Data.Dt=1;
Data.X=uint16(0.5*(CoordImages_PCO2_15(:,1)+CoordImages_PCO2_25(:,1)));
Data.U=(CoordImages_PCO2_15(:,1)-CoordImages_PCO2_25(:,1));%should be equal to 1 after stereo combination
Data.Y=uint16(0.5*(CoordImages_PCO2_15(:,2)+CoordImages_PCO2_25(:,2)));
Data.V=(CoordImages_PCO2_15(:,2)-CoordImages_PCO2_25(:,2));%should be equal to 1 after stereo combination
Data.C=100*ones(size(Data.U));
Data.FF=zeros(size(Data.U));
OutputFile=fullfile(OutputPath,[Cam '.civ'], 'im_2.nc');
errormsg=struct2nc(OutputFile,Data);
if isempty(errormsg)
    disp([OutputFile ' written'])
else
    disp(errormsg)
end

%% Thirdfake field, at Z=-3 PCO2
Data.Dt=1;
Data.X=uint16(0.5*(CoordImages_PCO2_25(:,1)+CoordImages_PCO2_35(:,1)));
Data.U=(CoordImages_PCO2_25(:,1)-CoordImages_PCO2_35(:,1));
Data.Y=uint16(0.5*(CoordImages_PCO2_25(:,2)+CoordImages_PCO2_35(:,2)));
Data.V=(CoordImages_PCO2_25(:,2)-CoordImages_PCO2_35(:,2));%should be equal to 1 after stereo combination
Data.C=100*ones(size(Data.U));
Data.FF=zeros(size(Data.U));
OutputFile=fullfile(OutputPath,[Cam '.civ'], 'im_3.nc');
errormsg=struct2nc(OutputFile,Data);
if isempty(errormsg)
    disp([OutputFile ' written'])
else
    disp(errormsg)
end



%% Direct check of calibration 
%Calib_PCO2=Data_0.GeometryCalib;
Slice.SliceCoord=[0 0 0;0 0 -1.5;0 0 -2.5;0 0 -3.5];% the four grid positions used

%% PCO1
Cam='PCO1'
XmlFile=fullfile('/.fsnet/project/coriolis/2026/26STAIRWAY_B/0_REF_FILES/CALIB_STEREO_23-10-26',Cam,'Calib_precision_0_23_10.xml')% reference calib xml file
XmlData=imadoc2struct(XmlFile,'GeometryCalib');
[Xphys_ref,Yphys_ref,Zphys]=phys_XYZ(XmlData.GeometryCalib,Slice,CoordImages_PCO1_0(:,1),CoordImages_PCO1_0(:,2),1); %phys position for the first plane Z=0

figure(1)
[Xphys_pts,Yphys_pts,Zphys]=phys_XYZ(XmlData.GeometryCalib,Slice,CoordImages_PCO1_15(:,1),CoordImages_PCO1_15(:,2),2); 
quiver(Xphys_ref,Yphys_ref,10*(Xphys_pts-Xphys_ref),10*(Yphys_pts-Yphys_ref),0)
hold on
quiver(45,20,0,1,0,'r')
h=text(47,20,'1 mm','Color',[1 0 0])
title([Cam 'z=-15,calib points'])
xlabel('x (cm)'); ylabel('y (cm)')

figure(2)
[Xphys_pts,Yphys_pts,Zphys]=phys_XYZ(XmlData.GeometryCalib,Slice,CoordImages_PCO1_25(:,1),CoordImages_PCO1_25(:,2),3); 
quiver(Xphys_ref,Yphys_ref,10*(Xphys_pts-Xphys_ref),10*(Yphys_pts-Yphys_ref),0)
hold on
quiver(45,20,0,1,0,'r')
h=text(47,20,'1 mm','Color',[1 0 0])
title([Cam 'z=-25 mm,calib points'])
xlabel('x (cm)'); ylabel('y (cm)')

figure(3)
[Xphys_pts,Yphys_pts,Zphys]=phys_XYZ(XmlData.GeometryCalib,Slice,CoordImages_PCO1_35(:,1),CoordImages_PCO1_35(:,2),4); 
quiver(Xphys_ref,Yphys_ref,10*(Xphys_pts-Xphys_ref),10*(Yphys_pts-Yphys_ref),0)
hold on
quiver(45,20,0,1,0,'r')
h=text(47,20,'1 mm','Color',[1 0 0])
title([Cam 'z=-35 mm,calib points'])
xlabel('x (cm)'); ylabel('y (cm)')

%% PCO2
Cam='PCO2'
XmlFile=fullfile('/.fsnet/project/coriolis/2026/26STAIRWAY_B/0_REF_FILES/CALIB_STEREO_23-10-26',Cam,'Calib_precision_0_23_10.xml')% reference calib xml file
XmlData=imadoc2struct(XmlFile,'GeometryCalib');
[Xphys_ref,Yphys_ref,Zphys]=phys_XYZ(XmlData.GeometryCalib,Slice,CoordImages_PCO2_0(:,1),CoordImages_PCO2_0(:,2),1); %phys position for the first plane Z=0

figure(11)
[Xphys_pts,Yphys_pts,Zphys]=phys_XYZ(XmlData.GeometryCalib,Slice,CoordImages_PCO2_15(:,1),CoordImages_PCO2_15(:,2),2); 
quiver(Xphys_ref,Yphys_ref,10*(Xphys_pts-Xphys_ref),10*(Yphys_pts-Yphys_ref),0)
hold on
quiver(45,20,0,1,0,'r')
h=text(47,20,'1 mm','Color',[1 0 0])
title([Cam 'z=-15,calib points'])
xlabel('x (cm)'); ylabel('y (cm)')

figure(12)
[Xphys_pts,Yphys_pts,Zphys]=phys_XYZ(XmlData.GeometryCalib,Slice,CoordImages_PCO2_25(:,1),CoordImages_PCO2_25(:,2),3); 
quiver(Xphys_ref,Yphys_ref,10*(Xphys_pts-Xphys_ref),10*(Yphys_pts-Yphys_ref),0)
hold on
quiver(45,20,0,1,0,'r')
h=text(47,20,'1 mm','Color',[1 0 0])
title([Cam 'z=-25 mm,calib points'])
xlabel('x (cm)'); ylabel('y (cm)')

figure(13)
[Xphys_pts,Yphys_pts,Zphys]=phys_XYZ(XmlData.GeometryCalib,Slice,CoordImages_PCO2_35(:,1),CoordImages_PCO2_35(:,2),4); 
quiver(Xphys_ref,Yphys_ref,10*(Xphys_pts-Xphys_ref),10*(Yphys_pts-Yphys_ref),0)
hold on
quiver(45,20,0,1,0,'r')
h=text(47,20,'1 mm','Color',[1 0 0])
title([Cam 'z=-35 mm,calib points'])
xlabel('x (cm)'); ylabel('y (cm)')





% 
% % 
% % %% create image at Z=1 cm
% % [XPhys,YPhys]=phys_XYZ(XmlData.GeometryCalib,XmlData.Slice,XIMA,YIMA,2);%phys coordinates at Z=1 cm 
% % [XIMA_0,YIMA_0]=px_XYZ(XmlData.GeometryCalib,XmlData.Slice,XPhys,YPhys,0);% corresponding image coordinates of the initial image
% % A1=interp2(XIMA,YIMA,double(A),XIMA_0,YIMA_0);% get the luminosity of tyhe initial image at the new points
% % im_new_name=regexprep(im_source,'fake_1.png','fake_2.png');
% % imwrite(uint8(A1),im_new_name)
% % 
% % %% create image at Z=2 cm
% % [XPhys,YPhys]=phys_XYZ(XmlData.GeometryCalib,XmlData.Slice,XIMA,YIMA,3);%phys coordinates at Z= 2 cm 
% % [XIMA_0,YIMA_0]=px_XYZ(XmlData.GeometryCalib,XmlData.Slice,XPhys,YPhys,0);% corresponding image coordinates of the initial image
% % A1=interp2(XIMA,YIMA,double(A),XIMA_0,YIMA_0);% get the luminosity of tyhe initial image at the new points
% % im_new_name=regexprep(im_source,'fake_1.png','fake_3.png');
% % imwrite(uint8(A1),im_new_name)