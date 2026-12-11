%'merge_proj_thermique': project on a polar grid data from the IR camera Telops
% the field transform 'phys_polar' is used
% To get the fields 'div' and 'curl', a projection object of type 'plane' with ProjMode='interp_tps' must be used
%------------------------------------------------------------------------
% function ParamOut=merge_proj_polar(Param)
%------------------------------------------------------------------------
%%%%%%%%%%% GENERAL TO ALL SERIES ACTION FCTS %%%%%%%%%%%%%%%%%%%%%%%%%%%
%
%OUTPUT
% GUIParam: sets options in the GUI series.fig needed for the function
%
%INPUT:
% In run mode, the input parameters are given as a Matlab structure Param copied from the GUI series.
% In batch mode, Param is the name of the corresponding xml file containing the same information
% when Param.Action.RUN=0 (as activated when the current Action is selected
% in series), the function ouput paramOut set the activation of the needed GUI elements
%
% Param contains the elements:(use the menu bar command 'export/GUI config' in series to 
% see the current structure Param)
%    .InputTable: cell of input file names, (several lines for multiple input)
%                      each line decomposed as {RootPath,SubDir,Rootfile,NomType,Extension}
%    .OutputSubDir: name of the subdirectory for data outputs
%    .OutputDirExt: directory extension for data outputs
%    .Action: .ActionName: name of the current activated function
%             .ActionPath:   path of the current activated function
%             .ActionExt: fct extension ('.m', Matlab fct, '.sh', compiled   Matlab fct
%             .RUN =0 for GUI input, =1 for function activation
%             .RunMode='local','background', 'cluster': type of function  use
%             
%    .IndexRange: set the file or frame indices on which the action must be performed
%    .FieldTransform: .TransformName: name of the selected transform function
%                     .TransformPath:   path  of the selected transform function
%    .InputFields: sub structure describing the input fields withfields
%              .FieldName: name(s) of the field
%              .VelType: velocity type
%              .FieldName_1: name of the second field in case of two input series
%              .VelType_1: velocity type of the second field in case of two input series
%              .Coord_y: name of y coordinate variable
%              .Coord_x: name of x coordinate variable
%    .ProjObject: %sub structure describing a projection plane (read from ancillary GUI set_object)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

%=======================================================================
% Copyright 2008-2026, LEGI UMR 5519 / CNRS UGA G-INP, Grenoble, France
%   http://www.legi.grenoble-inp.fr
%   Joel.Sommeria - Joel.Sommeria (A) univ-grenoble-alpes.fr
%
%     This file is part of the toolbox UVMAT.
%
%     UVMAT is free software; you can redistribute it and/or modify
%     it under the terms of the GNU General Public License as published
%     by the Free Software Foundation; either version 2 of the license,
%     or (at your option) any later version.
%
%     UVMAT is distributed in the hope that it will be useful,
%     but WITHOUT ANY WARRANTY; without even the implied warranty of
%     MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
%     GNU General Public License (see LICENSE.txt) for more details.
%=======================================================================

function GUIParam=merge_proj_thermique(Param)

%% set the input elements needed on the GUI series when the function is selected in the menu ActionName or InputTable refreshed
if isstruct(Param) && isequal(Param.Action.RUN,0)
    GUIParam.ActionParam='on';% indicate that specific parameter input is expected
    GUIParam.AllowInputSort='off';% allow alphabetic sorting of the list of input file SubDir (options 'off'/'on', 'off' by default)
    GUIParam.WholeIndexRange='off';% prescribes the file index ranges from min to max (options 'off'/'on', 'off' by default)
    GUIParam.NbSlice='off'; %nbre of slices ('off' by default)
    GUIParam.VelType='one';% menu for selecting the velocity type (options 'off'/'one'/'two',  'off' by default)
    GUIParam.FieldName='off';% menu for selecting the field (s) in the input file(options 'off'/'one'/'two', 'off' by default)
    GUIParam.FieldTransform = 'off';%do not request a transform function 
    GUIParam.ProjObject='on';%can use projection object(option 'off'/'on',
    GUIParam.Mask='off';%can use mask option   (option 'off'/'on', 'off' by default)
    GUIParam.OutputDirExt='.temperature';%set the output dir extension
    GUIParam.OutputFileMode='NbSlice';% '=NbInput': 1 output file per input file index, '=NbInput_i': 1 file per input file index i, '=NbSlice': 1 file per slice (no parallel processing)
    %check the input files
    GUIParam.CheckOverwriteVisible='off'; % manage the overwrite of existing files (default=1)
    if isfield(Param.IndexRange,'first_j'); first_j=Param.IndexRange.first_j; end
    if isfield(Param.IndexRange,'PairString'); PairString=Param.IndexRange.PairString; end
    FileInfo=Param.SeriesData.FileInfo{1};   
    if ~strcmp(FileInfo.FieldType,'image')
        msgbox_uvmat('ERROR','this function operates only on images')
        return
    end
    
         prompt = {'origin [x y] of polar coordinates';'reference radius';'reference angle(degrees)';'angle direction and switch x y(+/-)'};
    dlg_title = 'set the parameters for the polar coordinates';
    num_lines= 2;
    def     = { '[0 0]';'';'0';'+'};
    if isfield(Param,'ActionInput')
        if isfield(Param.ActionInput,'PolarCentre')
            def{1}=num2str(Param.ActionInput.PolarCentre);
        end
        if isfield(Param.ActionInput,'PolarReferenceRadius')
            def{2}=num2str(Param.ActionInput.PolarReferenceRadius);
        end
        if isfield(Param.ActionInput,'PolarReferenceAngle')
            def{3}=num2str(Param.ActionInput.PolarReferenceAngle);
        end
        if isfield(Param.ActionInput,'PolarAngleDirection')
            def{4}=Param.ActionInput.PolarAngleDirection;
        end
    end
    answer = inputdlg(prompt,dlg_title,num_lines,def);
    GUIParam.ActionInput.PolarCentre=str2num(answer{1}); 
    GUIParam.ActionInput.PolarReferenceRadius=str2double(answer{2}); 
    GUIParam.ActionInput.PolarReferenceAngle=str2double(answer{3}); 
    GUIParam.ActionInput.PolarAngleDirection=answer{4};
    return
end

%%%%%%%%%%%% STANDARD PART (DO NOT EDIT) %%%%%%%%%%%%
GUIParam=[]; %default output
RUNHandle=[];

%% read input parameters from an xml file if input is a file name (batch mode)
if ischar(Param)
    Param=xml2struct(Param);% read Param as input file (batch case)
    checkrun=false;
else
    RUNHandle=gcbo; % handle of the button RUN in the GUI series
    checkrun='true';
end


%% Input file info
NbView=size(Param.InputTable,1);%number of input file series (lines in InputTable)
CheckRelabel=false;
if isfield(Param.IndexRange,'Relabel')
    CheckRelabel=Param.IndexRange.Relabel;
end
NbSlice=[];
if isfield(Param.IndexRange,'NbSlice')
    NbSlice=Param.IndexRange.NbSlice;
end
XmlData=cell(NbView,1);
PairString=cell(NbView,1);
CheckImage=false(NbView,1);
%FileInfo=cell(NbView,1);
FileType=cell(NbView,1);
BitDepth=zeros(NbView,1);
NbSlice_calib=ones(NbView,1);%nbre of slices for Zindex in phys transform, =1 by default

%% get info on the input file series
if ~isfield(Param.IndexRange,'first_j')
    Param.IndexRange.first_j=1;
end
for iview=1:NbView
    XmlFileName=find_imadoc(Param.InputTable{iview,1},Param.InputTable{iview,2});
    if isempty(XmlFileName)
        disp('xml file for geometric calibration parameters missing');
    else
        [XmlData{iview},errormsg]=imadoc2struct(XmlFileName);%read the time from XmlFileName
        if ~isempty(errormsg)
            disp(errormsg)
            return
        end
    end
    XmlData{iview}.TransformInput.PolarCentre=Param.ActionInput.PolarCentre;
    XmlData{iview}.TransformInput.PolarReferenceRadius=Param.ActionInput.PolarReferenceRadius;
    XmlData{iview}.TransformInput.PolarReferenceAngle=Param.ActionInput.PolarReferenceAngle;
    XmlData{iview}.TransformInput.PolarAngleDirection=Param.ActionInput.PolarAngleDirection;
    if CheckRelabel && isfield(XmlData{iview},'FileSeries')% case relabel
        NbField_j=1;
        if isfield(XmlData{iview},'Time')
            NbField_j=size(XmlData{iview}.Time,1)-1;
        end
        [RootFile]=index2filename(XmlData{iview}.FileSeries,Param.IndexRange.first_i,Param.IndexRange.first_j,NbField_j);
        FirstFileName=fullfile(Param.InputTable{iview,1},Param.InputTable{iview,2},RootFile);
    else
        FullRootFile=fullfile(Param.InputTable{iview,1},Param.InputTable{iview,2},Param.InputTable{iview,3});
        if isfield(Param.IndexRange,'PairString')
            PairString{iview}=Param.IndexRange.PairString;
        end

        [i1,i2,j1,j2] = get_file_index(Param.IndexRange.first_i,Param.IndexRange.first_j,PairString{iview});
        FirstFileName=fullfile_indices(FullRootFile,Param.InputTable{iview,5},Param.InputTable{iview,4},i1,i2,j1,j2);%get first file name
    end
    FileInfo=get_file_info(FirstFileName);
    CheckImage(iview,1)=strcmp(FileInfo.FieldType,'image');
    BitDepth(iview)=NaN;% non integer image input
    if isfield(FileInfo,'BitDepth')
        BitDepth(iview)=FileInfo{iview}.BitDepth;
    end
    FileType{iview}=FileInfo.FileType;
    if isfield(XmlData{iview},'SliceCoord')
        NbSlice_calib(iview)=size(XmlData{iview}.SliceCoord,1);%nbre of slices for Zindex in phys transform
    end
end
if min(NbSlice_calib)~=max(NbSlice_calib)
    disp_uvmat('ERROR',' inconsitent numbers of slices',checkrun)
    return
end
ParamIn=[];

%% output file type
FileExtOut='.nc'; %netcdf output
RootFileOut='field';
NomTypeOut='_1';%default
if isfield(Param.IndexRange,'MaxIndex_j')
    if Param.IndexRange.MaxIndex_j-Param.IndexRange.MinIndex_j>0
        NomTypeOut='_1_1';
    end
end

%% define the directory for result file (with path=RootPath{1})
OutputDir=[Param.OutputSubDir Param.OutputDirExt];% subdirectory for output files
if ~isfield(Param,'InputFields')
    Param.InputFields.FieldName='';
end

%% Initialisation
tstart=tic; %used to record the computing time
CheckOverwrite=1;%default
if isfield(Param,'CheckOverwrite')
    CheckOverwrite=Param.CheckOverwrite;
end
OutputPath=fullfile(Param.OutputPath,num2str(Param.Experiment),num2str(Param.Device));
CheckRelabel=isfield(Param.IndexRange,'Relabel' )&& Param.IndexRange.Relabel;%=true for index relabeling (PCO)


%% List of field indices
Index_i_series=Param.IndexRange.first_i:Param.IndexRange.incr_i:Param.IndexRange.last_i;
if isfield(Param.IndexRange,'last_j')
    Index_j_series=Param.IndexRange.first_j:Param.IndexRange.incr_j:Param.IndexRange.last_j;
else
    Index_j_series=1;
end

%% Initialise time averaging
Npx=FileInfo.Width;
Npy=FileInfo.Height;
NbAver=10;
A=zeros(Npy,Npx,NbAver);
i_ref=Index_i_series(1);

%% MAIN LOOP ON FIELDS INDICES
iview=1;index_j=1;
init=true;
for index_i=Index_i_series
    if ~isempty(RUNHandle) && ~strcmp(get(RUNHandle,'BusyAction'),'queue')
        disp('program stopped by user')
        return
    end
    index_out=NbAver*(floor((index_i-1)/NbAver)+1);
    OutputFile=fullfile_indices(fullfile(OutputPath,OutputDir,RootFileOut),FileExtOut,NomTypeOut,index_out);
    if ~CheckOverwrite && exist(OutputFile,'file')
        disp(['existing output file ' OutputFile ' already exists, skip to next field'])
        continue% skip iteration if the mode overwrite is desactivated and the result file already exists
    end
    
    %% generating the name of the input field
    [i1,i2,j1,j2] = get_file_index(index_i,index_j,PairString{iview});
    if CheckRelabel
        [InputFile,FrameIndex]=index2filename(XmlData{iview}.FileSeries,i1,j1,NbField_j);
        FullInputFile=fullfile(Param.InputTable{iview,1},Param.InputTable{iview,2},InputFile);
    else
        NomType=Param.InputTable{iview,4};
        FullRootFile=fullfile(Param.InputTable{iview,1},Param.InputTable{iview,2},Param.InputTable{iview,3});
        FullInputFile=fullfile_indices(FullRootFile,Param.InputTable{iview,5},NomType,i1,i2,j1,j2);
        if isfield(FileInfo,'NumberOfFrames') && FileInfo.NumberOfFrames>1
            if strcmp(NomType,'-1_1')
                FrameIndex=index_j;
            else
                FrameIndex=index_i;
            end
        else
            FrameIndex=1;
        end

    end
    %% reading input file(s)
    [DataRead,~,errormsg] = read_field(FullInputFile,FileType{iview},ParamIn,FrameIndex);
    if isempty(errormsg)
        disp([FullInputFile ' read OK'])
    else
        disp_uvmat('ERROR',['ERROR in merge_proj/read_field/' errormsg],checkrun)
        return
    end
    A(:,:,index_i-i_ref+1)=DataRead.A;
    if mod(index_i,NbAver)==0% result will be transformed in polar and stored
      %  MergeData=DataRead;
        AMean=mean(A,3);
        MergeData.ZIndex=1;
       A=zeros(Npy,Npx,NbAver);
       i_ref=index_i+1;

        %% spatial filtering
        AMean=filter2((1/9)*ones(3,3),AMean);

        %% Projection on a polar plane
        ZIndex=1;
        [A_polar,radius,theta,Z]=phys_ima_polar(AMean,XmlData{1},ZIndex,Param.ProjObject);

        %% recording the merged field as netcdf file
         if init
            MergeData.ListGlobalAttribute={'Conventions','Source','Program','PolarCentre','PolarReferenceRadius','PolarReferenceAngle','PolarAngleDirection','Z','DateTimeStartUTC','Time','TimeUnit'};
            MergeData.Conventions='uvmat';
            MergeData.Source='TelopsIR';
            MergeData.Program=mfilename;
            if isfield(Param,'UvmatRevision') && ischar(Param.UvmatRevision)
                MergeData.Program=[MergeData.Program ', uvmat ' Param.UvmatRevision];
            end
            MergeData.PolarCentre=Param.ActionInput.PolarCentre;
            MergeData.PolarReferenceRadius=Param.ActionInput.PolarReferenceRadius;
            MergeData.PolarReferenceAngle=Param.ActionInput.PolarReferenceAngle;
            MergeData.PolarAngleDirection=Param.ActionInput.PolarAngleDirection;
            if isfield (Param,'ProjObject')
                MergeData.ListGlobalAttribute=[ MergeData.ListGlobalAttribute {'ProjMode','CoordUnit'}];
                MergeData.ProjMode=Param.ProjObject.ProjMode;
              %  MergeData.RangeInterp=Param.ProjObject.RangeInterp;
                MergeData.CoordUnit=Param.ProjObject.CoordUnit;
            end
            MergeData.Z=Z;
            MergeData.DateTimeStartUTC=char(FileInfo.DateTimeStartUTC);
            MergeData.TimeUnit='s';
            MergeData.ListVarName={'theta','radius','Temperature'};          
            MergeData.VarDimName={'theta','radius',{'theta','radius'}};
            MergeData.VarAttribute{1}.long_name='angle in radians * PolarReferenceRadius (unit=cm)';
            MergeData.VarAttribute{2}.long_name='radius minus PolarReferenceRadius (cm)';
            MergeData.VarAttribute{3}.scale_factor=1/2000;%scale factor for temperature
            MergeData.VarAttribute{3}.add_offset=30;% will read temperature in Celsius
            MergeData.VarAttribute{3}.units='degree Celsius';
            init=false;
         end
        MergeData.Time= XmlData{1}.Time(2,index_i-round(NbAver/2)+1);          %% Time
         MergeData.theta=theta;
         MergeData.radius=radius;
         MergeData.Temperature=intmin('int16')*ones(numel(theta),numel(radius),'int16');% set temperature record to the minimum (negative) integer by default
        MergeData.Temperature(~isnan(A_polar))=int16(2000*(A_polar(~isnan(A_polar))-303.15));% Difference with 30 °C
     
        error=struct2nc(OutputFile,MergeData);%save result file
        if isempty(error)
            disp(['output file ' OutputFile ' written'])
        else
            disp(error)
        end
    end
end
ellapsed_time=toc(tstart);
disp(['total ellapsed time ' num2str(ellapsed_time/60,2) ' minutes'])
NbField=numel(Index_i_series)*numel(Index_j_series);
disp([ num2str(ellapsed_time/(60*NbField),3) ' minutes per iteration'])






  

