%'civ_series_multiframe': PIV function activated by the general GUI series, can accumulate correlations on NbRack successive image pairs in mode Di
% --- call the sub-functions:
%  'parciv.m' PIV function itself, adpated to parallel processing (loop
%  parfor instead of for)
%  'civ.m': same as parciv, but with usual loop 'for', suitable for cluster
%  dispatch (no parallel processing inside functions)
%   filter_tps: make interpolation-smoothing by thin plate spline method
%------------------------------------------------------------------------
% function [GUIParam,errormsg]= civ_series_multiframe(Param)
%
%OUTPUT
% GUIParam=structure containing the input parameters sent to the GUI series in the interactive selection phase
%INPUT:
% Param: Matlab structure of input  parameters
%     Param contains info of the GUI series using the fct read_GUI.
%     Param.Action.RUN = 0 (to set the status of the GUI series) or =1 to RUN the computation
%     Param.InputTable: sets the input file(s)
%           if absent, the fct looks for input data in Param.ActionInput     (test mode)
%     Param.OutputSubDir: sets the folder name of output file(s,
%           if absent no file is produced, result in the output structure Data (test mode)
%     Param.ActionInput: substructure with the parameters provided by the
%     GUI civ_inputi
%                      .Civ1: parameters for civ1cc
%                      .Fix1: parameters for detect_false1
%                      .Patch1:
%                      .Civ2: for civ2
%                      .Fix2:
%                      .Patch2:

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

function [GUIParam,errormsg]= civ_series_multiframe(Param)
errormsg='';
GUIParam=[];

%% set the input elements needed on the GUI series when the action is selected in the menu ActionName or InputTable refreshed
if isstruct(Param) && isequal(Param.Action.RUN,0)% function activated from the GUI series but not RUN
    iview_image=[];
    iview_nc=[];
    GUIParam.aborted=true;% prescribe input abortion by the GUI series if this is not changed at the nd of the input process
    if isfield(Param.SeriesData,'FileInfo')&& ~isempty(Param.SeriesData.FileInfo)
        for iview=1:numel(Param.SeriesData.FileInfo)
            FieldType{iview}=Param.SeriesData.FileInfo{iview}.FieldType;
        end
        iview_image=find(strcmp('image',FieldType));
        iview_nc=find(strcmp('civdata',FieldType));
        if numel(iview_image)>1
            msgbox_uvmat('ERROR','only one input image series must be used as input')
            return
        end
        if numel(iview_nc)>1
            msgbox_uvmat('ERROR','more than one civdata file used as input')
            return
        end
    end
    if ~isempty(iview_nc)&& isempty(iview_image)% %civdata introduced as sole input
        if isfield(Param.SeriesData.FileInfo{iview_nc},'CivImageA')
            ImageName=Param.SeriesData.FileInfo{iview_nc}.CivImageA;
            hseries=get(gcbo,'parent');
            hhseries=guidata(hseries);
            series('display_file_name',hhseries,ImageName,'append');%append the image series to the input list
        else
            msgbox_uvmat('ERROR','an input image series needs to be introduced')
        end
        return
    end
    path_series=fileparts(which('series'));
    addpath(fullfile(path_series,'series'))
    AppData=civ_input(Param);% introduce the civ parameters using the GUI civ_input
    if isvalid(AppData)
        GUIParam.ActionInput=read_app(AppData);% read the input parameters from the GUI civ_input
        delete(AppData)
        %        close(AppData)
    else
        return
        %        GUIParam=Param;% if  civ_input has been closed without OK, keep previous parameters
    end

    GUIParam.Program=mfilename;%gives the name of the current function
    GUIParam.AllowInputSort='off';% allow alphabetic sorting of the list of input file SubDir (options 'off'/'on', 'off' by default)
    GUIParam.WholeIndexRange='off';% prescribes the file index ranges from min to max (options 'off'/'on', 'off' by default)
    GUIParam.NbSlice='off'; %nbre of slices ('off' by default)
    GUIParam.VelType='off';% menu for selecting the velocity type (options 'off'/'one'/'two',  'off' by default)
    GUIParam.FieldName='on';% menu for selecting the field (s) in the input file(options 'off'/'one'/'two', 'off' by default)
    GUIParam.FieldTransform = 'off';%can use a transform function
    GUIParam.ProjObject='off';%can use projection object(option 'off'/'on',
    GUIParam.Mask='off';%can use mask option   (option 'off'/'on', 'off' by default)
    GUIParam.OutputDirExt='.civ';%set the output dir extension
    GUIParam.OutputSubDirMode='last'; %select the last subDir in the input table as root of the output subdir name (option 'all'/'first'/'last', 'all' by default)
    GUIParam.OutputFileMode='NbInput_i';% one output file expected per value of i index (used for waitbar)
    GUIParam.CheckOverwriteVisible='on'; % manage the overwrite of existing files (default=1)
    if isfield(GUIParam,'ActionInput') && isfield(GUIParam.ActionInput,'PairIndices') && isequal(GUIParam.ActionInput.PairIndices.ListPairMode,'pair j1-j2')
        GUIParam.IndexRange_j='off';%no j index display in series
    end
    GUIParam.aborted=false;% allow continuation by the GUI series, indicate that the input process has been completed
    return
end

%% read input parameters from an xml file if input is a file name (batch mode)
if ischar(Param)
    Param=xml2struct(Param);% read Param as input file (batch case)
    checkrun=false;
else %interactive mode
    RUNHandle=gcbo;
    checkrun=true;
end

%% test input
if ~isfield(Param,'ActionInput')
    disp_uvmat('ERROR','no parameter set for PIV',checkrun)
    return
end
inv_scale_factor=100; % scale factor of displacements for uin16 records in netcdf files (dx expressed in pixels)
%inv_scale_factor=[];% no scale factor, displacements written as single precision real
NbRack=Param.ActionInput.NbRack; % number of images used for the sliding correlation
ind_beg=floor((NbRack-1)/2);ind_end=floor(NbRack/2);% range of indices index-ind_beg:index+ind_end around the current frame index

%% input frame indexing
CheckRelabel=isfield(Param.IndexRange,'Relabel' )&& Param.IndexRange.Relabel;%=true for index relabeling (PCO)
ref_i=Param.IndexRange.first_i:Param.IndexRange.incr_i:Param.IndexRange.last_i;% list of reference i indices
if isfield(Param.IndexRange,'first_j')
    ref_j=Param.IndexRange.first_j:Param.IndexRange.incr_j:Param.IndexRange.last_j; %list of reference j indices
    [ref_i_list,ref_j_list]=meshgrid(ref_i,ref_j);
else
    ref_i_list=ref_i;
    ref_j_list=ones(size(ref_i));
end
if Param.ActionInput.CheckCiv1
    iview_Ima=1;% usual PIV, the image series is on the first line of the table
    iview_nc=[];
else % Civ1 has been already stored in a netcdf file input
    if strcmp(Param.InputTable{1,5},'.nc')
        iview_nc=1;
        iview_Ima=2;% the second line is used for the input images
    elseif size(Param.InputTable,1)>=2 && strcmp(Param.InputTable{2,5},'.nc')
        iview_nc=2;
        iview_Ima=1;% the first line is used for the input images
    end
    PairString='';
    if isfield(Param.IndexRange,'PairString')
        PairString=Param.IndexRange.PairString{iview_nc};
    end
end
MaxIndex_j=1;MinIndex_j=1;
if isfield(Param.IndexRange,'MaxIndex_j')&& isfield(Param.IndexRange,'MinIndex_j')&& numel(Param.IndexRange.MinIndex_j)>=iview_Ima
    MaxIndex_j=Param.IndexRange.MaxIndex_j(iview_Ima);
    MinIndex_j=Param.IndexRange.MinIndex_j(iview_Ima);
end
PairCiv2=[];%default
switch Param.ActionInput.ListCompareMode
    case 'PIV'
        if isfield(Param.ActionInput.PairIndices,'ListPairCiv2')
            PairCiv2=Param.ActionInput.PairIndices.ListPairCiv2;%string which determines the civ2 pair
        end
        if isempty(iview_nc)% if Civ1 is performed
            PairCiv1=Param.ActionInput.PairIndices.ListPairCiv1;
            [i1_series_Civ1,i2_series_Civ1,j1_series_Civ1,j2_series_Civ1,NomTypeNc]=...
                find_pair_indices(PairCiv1,ref_i_list,ref_j_list,MinIndex_j,MaxIndex_j);
            if i1_series_Civ1(1)<1+ind_beg
                disp_uvmat('ERROR', ['first frame index smaller than 1 in ' PairCiv1],checkrun)
                return
            end
            %determine frame indices for input with movie or other multiframe input file
            if isempty(j1_series_Civ1)||isequal(max(j1_series_Civ1),1)% simple movie with index i
                FrameIndex_A_Civ1=i1_series_Civ1;
                FrameIndex_B_Civ1=i2_series_Civ1;
                j1_series_Civ1=ones(size(i1_series_Civ1));
                if strcmp(Param.ActionInput.ListCompareMode,'PIV')
                    j2_series_Civ1=ones(size(i1_series_Civ1));
                end
                Check_j_Civ1=false;
            else % movie for each burst or volume (index j)
                disp_uvmat('ERROR', 'multiframe correlation only implemented for simple series, no index j',checkrun)
                return
                FrameIndex_A_Civ1=j1_series_Civ1;
                FrameIndex_B_Civ1=j2_series_Civ1;
                Check_j_Civ1=true;
            end
        else% we start from an existing Civ1 file
            NomTypeNc=Param.InputTable{iview_nc,4};
        end
        if ~isempty(PairCiv2)
            [i1_series_Civ2,i2_series_Civ2,j1_series_Civ2,j2_series_Civ2]=...
                find_pair_indices(PairCiv2,ref_i_list,ref_j_list,MinIndex_j,MaxIndex_j);
            if i1_series_Civ2(1)<1
                disp_uvmat('ERROR', ['first frame index smaller than 1 in ' PairCiv2],checkrun)
                return
            end
        end
        if Param.ActionInput.CheckCiv2
            %determine frame indices for input with movie or other multiframe input file
            if isempty(j1_series_Civ2)% simple movie with index i
                FrameIndex_A_Civ2=i1_series_Civ2;
                FrameIndex_B_Civ2=i2_series_Civ2;
                j1_series_Civ2=ones(size(i1_series_Civ2));
                if strcmp(Param.ActionInput.ListCompareMode,'PIV')
                    j2_series_Civ2=ones(size(i1_series_Civ2));
                end
                Check_j_Civ2=false;
            else % movie for each burst or volume (index j)
                FrameIndex_A_Civ2=j1_series_Civ2;
                FrameIndex_B_Civ2=j2_series_Civ2;
                Check_j_Civ2=true;
            end
        end

    case 'displacement'
        if isfield(Param.ActionInput,'OriginIndex')
            i1_series_Civ1=Param.ActionInput.OriginIndex*ones(size(i1_series{1}));
        else
            i1_series_Civ1=ones(size(i1_series{1}));
        end
        i1_series_Civ2=i1_series_Civ1;
        i2_series_Civ1=i1_series{1};
        i2_series_Civ2=i1_series{1};
        j1_series_Civ1=[];% no j index variation for the ref image
        j1_series_Civ2=[];
        if isempty(j1_series{1})
            j2_series_Civ1=ones(size(i1_series_Civ1));
        else
            j2_series_Civ1=j1_series{1};% if j index exist
        end
        j2_series_Civ2=j2_series_Civ1;
        NomTypeNc='_1';
end
CheckVolumeScan= strcmp(NomTypeNc,'_1-2_1');

%% number of fields to calculate
if Param.ActionInput.CheckCiv2 % Civ2 is performed
    NbField=numel(i1_series_Civ2);
else
    NbField=numel(i1_series_Civ1);
end


%% get timing from the ImaDoc file or input video
XmlFileName=find_imadoc(Param.InputTable{iview_Ima,1},Param.InputTable{iview_Ima,2});
Time=[];
if ~isempty(XmlFileName)
    XmlData=imadoc2struct(XmlFileName);%read the time from XmlFileName
    if isfield(XmlData,'Time')
        Time=XmlData.Time;
    end
    if isfield(XmlData,'Camera')
        if isfield(XmlData.Camera,'NbSlice')&& ~isempty(XmlData.Camera.NbSlice)
            NbSlice_calib{iview_Ima}=XmlData.Camera.NbSlice;% Nbre of slices for Zindex in phys transform
        end
        if isfield(XmlData.Camera,'TimeUnit')&& ~isempty(XmlData.Camera.TimeUnit)
            TimeUnit=XmlData.Camera.TimeUnit;
        end
    end
end

%% prepare output Data
if CheckRelabel
    RootFileOut='frame';%  root name of the input files not relevant
else
    RootFileOut=Param.InputTable{iview_Ima,3};% reproduce the root name of the input files
end
root_ncfile_out=fullfile(Param.OutputPath,Param.Experiment,Param.Device,[Param.OutputSubDir Param.OutputDirExt],RootFileOut);
ListGlobalAttributeCommon={'Conventions','Program','CivStage','Time','Dt'};% global attributes to be stored in the output file to document the process
Data.Conventions='uvmat/civdata/compress';% states the conventions used for the description of field variables and attributes
Data.Program=mfilename;
if isfield(Param,'UvmatRevision') && ischar(Param.UvmatRevision)
    Data.Program=[Data.Program ', uvmat ' Param.UvmatRevision];
end
Data.CivStage=0;%default
if NbRack>1
    ListGlobalAttributeCommon=[ListGlobalAttributeCommon {'NbRack'}];
    Data.NbRack=NbRack;
end
if Param.ActionInput.CheckMask
     ListGlobalAttributeCommon=[ListGlobalAttributeCommon {'MaskName'}];
end
if Param.ActionInput.CheckBackground
     ListGlobalAttributeCommon=[ListGlobalAttributeCommon {'BackgroundName'}];
end
if Param.ActionInput.CheckRescale
     ListGlobalAttributeCommon=[ListGlobalAttributeCommon {'Maxtanh'}];
     Data.Maxtanh=num2str(Param.ActionInput.Maxtanh);
end

%% Initialisation and possible grid file for positions and correlation boxes
maskoldname='';% initiate the mask name
backgroundoldname='';
BackgroundImage=[];
FileType_Ima='';
ncfile_in='';
CheckOverwrite=true;%default
if isfield(Param,'CheckOverwrite')%over write condition
    CheckOverwrite=Param.CheckOverwrite;
end
CheckStage=[Param.ActionInput.CheckCiv1  Param.ActionInput.CheckFix1 Param.ActionInput.CheckPatch1...
    Param.ActionInput.CheckCiv2  Param.ActionInput.CheckFix2 Param.ActionInput.CheckPatch2];
CivStageStart=find(CheckStage,1);
RootPath_Ima=Param.InputTable{iview_Ima,1};
RootFile_Ima=Param.InputTable{iview_Ima,3};
SubDir_Ima=Param.InputTable{iview_Ima,2};
NomType_Ima=Param.InputTable{iview_Ima,4};
FileExt_Ima=Param.InputTable{iview_Ima,5};
if Param.ActionInput.CheckCiv1
    par_civ1=Param.ActionInput.Civ1;% parameters for civ1
    if par_civ1.CheckGrid &&~isempty(par_civ1.Grid) % case of input grid
        [GridData,~,~,errormsg]=nc2struct(Param.ActionInput.Civ1.Grid);
        if ~isempty(errormsg)
            disp_uvmat('ERROR',['input grid :' errormsg])
            return
        end
        par_civ1.Grid=double(GridData.Grid);
        par_civ1.CorrBoxSize=double(GridData.CorrBoxSize);
    end
end
if Param.ActionInput.CheckCiv2
    par_civ2=Param.ActionInput.Civ2;% parameters for civ1
    if par_civ2.CheckGrid &&~isempty(par_civ2.Grid) % case of input grid
        [GridData,~,~,errormsg]=nc2struct(Param.ActionInput.Civ2.Grid);
        if ~isempty(errormsg)
            disp_uvmat('ERROR',['input grid :' errormsg])
            return
        end
        par_civ2.Grid=double(GridData.Grid);
        par_civ2.CorrBoxSize=double(GridData.CorrBoxSize);
    end
end


%%%%%%--------------------MAIN LOOP ON FIELD SERIES -------------%%%%%%
for ifield=1:NbField
    tstart=tic;
    time_civ1=0;
    time_patch1=0;
    time_civ2=0;
    time_patch2=0;

    if  checkrun && ~strcmp(get(RUNHandle,'BusyAction'),'queue')%allow for interactive kill
        disp('program stopped by user')
        break
    end
    Data.ListGlobalAttribute=ListGlobalAttributeCommon;% reinitialise the list og global attributes
    if Param.ActionInput.CheckCiv1% output ncfile then labeled by civ2 pair
        i1_civ1=i1_series_Civ1(ifield);
        i2_civ1=i1_civ1;
        if ~isempty(i2_series_Civ1)
            i2_civ1=i2_series_Civ1(ifield);
        end
        j1_civ1=j1_series_Civ1(ifield);
        if Check_j_Civ1
            j2_civ1=j2_series_Civ1(ifield);
        else
             j2_civ1=j1_civ1;
        end
    end
    if Param.ActionInput.CheckCiv2% output ncfile then labeled by civ2 pair
        i1_civ2=i1_series_Civ2(ifield);
        i2_civ2=i1_civ2;
        if ~isempty(i2_series_Civ2)
            i2_civ2=i2_series_Civ2(ifield);
        end
        j1_civ2=1;
        if ~isempty(j1_series_Civ2)
            j1_civ2=j1_series_Civ2(ifield);
        end
        j2_civ2=j1_civ2;
        if ~isempty(j2_series_Civ2)
            j2_civ2=j2_series_Civ2(ifield);
        end
        if strcmp(Param.ActionInput.ListCompareMode,'PIV')
            ncfile_out=fullfile_indices(root_ncfile_out,'.nc',NomTypeNc,i1_civ2,i2_civ2,j1_civ2,j2_civ2);
        else % displacement
            ncfile_out=fullfile_indices(root_ncfile_out,'.nc',NomTypeNc,i2_civ2,[],j2_civ2);
        end
        if ~isempty(iview_nc)
            if strcmp(Param.ActionInput.ListCompareMode,'PIV')
                rootncfile=fullfile(Param.InputTable{iview_nc,1},Param.InputTable{iview_nc,2},Param.InputTable{iview_nc,3});
                [i1_nc,i2_nc,j1_nc,j2_nc] = get_file_index(ref_i_list(ifield),ref_j_list(ifield),PairString);
                ncfile_in=fullfile_indices(rootncfile,Param.InputTable{iview_nc,5},Param.InputTable{iview_nc,4},i1_nc,i2_nc,j1_nc,j2_nc);
            else % displacement
                ncfile_in=fullfile_indices(rootncfile,Param.InputTable{iview_nc,5},Param.InputTable{iview_nc,4},i2_civ2,[],j2_civ2);
            end
        end
    elseif Param.ActionInput.CheckCiv1 % Civ1 done without Civ2
        if strcmp(Param.ActionInput.ListCompareMode,'PIV')
            ncfile_out=fullfile_indices(root_ncfile_out,'.nc',NomTypeNc,i1_civ1,i2_civ1,j1_civ1,j2_civ1);
        else % displacement
            ncfile_out=fullfile_indices(root_ncfile_out,'.nc',NomTypeNc,i2_civ1,[],j2_civ1);
        end
    else% Patch1 or Fix1 only done
        if strcmp(Param.ActionInput.ListCompareMode,'PIV')
            ncfile_out=fullfile_indices(root_ncfile_out,'.nc',Param.InputTable{iview_nc,4},i1_nc,i2_nc,j1_nc,j2_nc);
        else % displacement
            ncfile_out=fullfile_indices(root_ncfile_out,'.nc',Param.InputTable{iview_nc,4},i2_nc,[],j2_nc);
        end

    end
    if ~CheckOverwrite && exist(ncfile_out,'file')% check the existence and validity of the existing output file
        [~,~,~,errormsg]=nc2struct(ncfile_out,'ListGlobalAttribute','CivStage');
        if isempty(errormsg)
            disp(['existing output file ' ncfile_out ' already exists, skip to next field'])
            continue% skip iteration if the mode overwrite is desactivated and the result file already exists and reads well
        end
    end
    ImageName_A='';ImageName_B='';%default
    VideoObject_A=[];VideoObject_B=[];
    Data.FF=[];%default

    %% image preprocessing %%%%%%%%%%%%%%%%%%%%%%%%
    if Param.ActionInput.CheckBackground  && (Param.ActionInput.CheckCiv1 ||  Param.ActionInput.CheckCiv2)  % if PIV  computation is requested
        BkgndRootName=Param.ActionInput.Background;
        [BackgroundExt,BackgroundName]=fileparts(BkgndRootName);
        if isempty(fileparts(BackgroundExt))% relative path defined
            RootName=fullfile(RootPath_Ima,SubDir_Ima);
            BkgndRootName=fullfile([RootName BackgroundExt],BackgroundName);
        end
        IndexPeriod=[];
        if isfield(Param.ActionInput,'BkgndPeriod')
            IndexPeriod=Param.ActionInput.BkgndPeriod;
        end
    end
    NbSlice=[];
    if isfield(Param.ActionInput,'NbSlice')
        NbSlice=Param.ActionInput.NbSlice;
    end

    %%%%%%%%%%%%%%%%%%%%%%%% Civ1 %%%%%%%%%%%%%%%%%%%%%%%%
    if CivStageStart==1 % if Civ1 computation is requested
        tstart_civ1=tic;
        disp('civ1 started')
        ind_frame_A_Civ1=i1_series_Civ1(ifield)-ind_beg:i1_series_Civ1(ifield)+ind_end;% list of first frame indices for the current rack of NbRack frames
        ind_frame_B_Civ1=i2_series_Civ1(ifield)-ind_beg:i2_series_Civ1(ifield)+ind_end;% list of second frame indices for the current rack
        ImageName_A=cell(NbRack,1);%list of image names A
        ImageName_B=cell(NbRack,1);%list of image names B
        FrameIndex_A=ones(NbRack,1);%list of frame indices inside file ImageName_A (for multimage files or movies)
        FrameIndex_B=ones(NbRack,1);
        for ind_rack=1:NbRack
            if strcmp(Param.ActionInput.ListCompareMode,'displacement')
                ImageName_A{ind_rack}=Param.ActionInput.RefFile;
                FrameIndex_A(ind_rack)=1;
            elseif CheckRelabel
                [RootFile,FrameIndex_A(ind_rack)]=index2filename(XmlData.FileSeries,ind_frame_A_Civ1(ind_rack),j1_series_Civ1(ifield),MaxIndex_j);
                ImageName_A{ind_rack}=fullfile(RootPath_Ima,SubDir_Ima,RootFile);
            else
                RootName_Ima=fullfile(RootPath_Ima,SubDir_Ima,RootFile_Ima);
                ImageName_A{ind_rack}=fullfile_indices(RootName_Ima,FileExt_Ima,NomType_Ima,ind_frame_A_Civ1(ind_rack),[],j1_series_Civ1(ifield));
                FrameIndex_A(ind_rack)=1;%FrameIndex_A_Civ1(ifield);
            end
            if CheckRelabel
                [RootFile,FrameIndex_B(ind_rack)]=index2filename(XmlData.FileSeries,ind_frame_B_Civ1(ind_rack),j2_series_Civ1(ifield),MaxIndex_j);
                ImageName_B{ind_rack}=fullfile(RootPath_Ima,SubDir_Ima,RootFile);
            else
                ImageName_B{ind_rack}=fullfile_indices(RootName_Ima,FileExt_Ima,NomType_Ima,ind_frame_B_Civ1(ind_rack),[],j2_series_Civ1(ifield));
                FrameIndex_B(ind_rack)=1;%FrameIndex_B_Civ1(ifield);
            end
        end

        %% get file info on the image series and timing from movies (if not yet set by the xml file)
        if ifield==1
            FileInfo=get_file_info(ImageName_A{1});
            FileType_Ima=FileInfo.FileType;
            % get the times if not yet determined from the xml data
            if isempty(Time) && ismember(FileType_Ima,{'video','cine_phantom','telopsIR'})% case of video input
                Time=zeros(2,FileInfo_A.NumberOfFrames+1);
                Time(2,:)=(0:1/FileInfo_A.FrameRate:(FileInfo_A.NumberOfFrames)/FileInfo_A.FrameRate);
                if ~isempty(j1_series_Civ1) && j1_series_Civ1~=1
                    Time=Time';
                end
            end
            if ~isempty(FileType_Ima) && isempty(Time)% Time = index i +0.001 index j by default
                MaxIndex_i=max(i2_series_Civ1);
                MaxIndex_j=max(j2_series_Civ1);
                Time=(1:MaxIndex_i)'*ones(1,MaxIndex_j);
                Time=Time+0.001*ones(MaxIndex_i,1)*(1:MaxIndex_j);
                Time=[zeros(1,MaxIndex_j);Time];% insert a first line of zeros
                Time=([zeros(MaxIndex_i+1,1) Time])';% insert a first column of zeros
            end
        end

        %% time of the result
        Time2=mean(Time(j2_civ1+1,i2_civ1-ind_beg+1:i2_civ1+ind_end+1));%Time of the second images, averaged along the sliding series
        if strcmp(Param.ActionInput.ListCompareMode,'displacement')
            Data.Time=Time2;% the Time is the Time of the second image, averaged along the sliding series
            Data.Dt=1;% Time interval is 1, to yield displacement instead of velocity=displacement/Dt at reading
        else
            Time1=mean(Time(j1_civ1+1,i1_civ1-ind_beg+1:i1_civ1+ind_end+1));
            Data.Time=0.5*(Time1+Time2);% the Time is the Time at the middle of the image pair
            Data.Dt=Time2-Time1;  % Dt to record in the outfile file, may be later overrid by Civ2
        end

        %% get background image name if requested
        if isfield(Param.ActionInput,'CheckBackground') && Param.ActionInput.CheckBackground
            backgroundname=get_background_name(BkgndRootName,floor((i1_civ1+i2_civ1)/2),j1_civ1,NbSlice,CheckVolumeScan,IndexPeriod);
            Data.BackgroundName=backgroundname;
            if ~strcmp(backgroundoldname,backgroundname)% background image needs to be read
                BackgroundImage=uint16(imread(backgroundname));%update the background, an store it for future use
                backgroundoldname=backgroundname;% preserve the name for next iteration (to avoid reading the background image again)
            end
        end

        %% Read the image racks
        disp(ImageName_A)
        disp(ImageName_B)
        disp(FrameIndex_A)
         disp(FrameIndex_B)
        tstart_input=tic;% start of the timer for image reading
        par_civ1.ImageA=read_image_rack(ImageName_A,FrameIndex_A,FileInfo.Height,FileInfo.Width,FileType_Ima,BackgroundImage,Param);
        par_civ1.ImageB=read_image_rack(ImageName_B,FrameIndex_B,FileInfo.Height,FileInfo.Width,FileType_Ima,BackgroundImage,Param);
        time_input=toc(tstart_input);

        %% rescale image luminosity if requested
        if isfield(Param.ActionInput,'CheckRescale') && Param.ActionInput.CheckRescale
            par_civ1.ImageA =Param.ActionInput.Maxtanh*tanh(double(par_civ1.ImageA)/Param.ActionInput.Maxtanh);
            par_civ1.ImageB=Param.ActionInput.Maxtanh.*tanh(double(par_civ1.ImageB)/Param.ActionInput.Maxtanh);
        end

        list_param=(fieldnames(Param.ActionInput.Civ1))';
        list_param(strcmp('TestCiv1',list_param))=[];% remove the parameter TestCiv1 from the list
        Civ1_param=regexprep(list_param,'^.+','Civ1_$0');% insert 'Civ1_' before  each string in list_param
        Civ1_param=[{'Civ1_ImageA','Civ1_ImageB','Civ1_FrameIndexA','Civ1_FrameIndexB','Civ1_Dt'} Civ1_param]; %insert the names of the two input images
        %indicate the values of all the global attributes in the output data
        Data.Civ1_ImageA=strjoin(ImageName_A,'\n');
        Data.Civ1_ImageB=strjoin(ImageName_B,'\n');
      %  Data.Civ1_FrameIndexA=1;
       % Data.Civ1_FrameIndexB=1;
        if ~isequal(FrameIndex_A,ones(NbRack,1))
            Data.Civ1_FrameIndexA=FrameIndex_A;
        end
        if ~isequal(FrameIndex_B,ones(NbRack,1))
            Data.Civ1_FrameIndexB=FrameIndex_B;
        end
%         i1_civ1=i1_series_Civ1(ifield);
%         i2_civ1=i1_civ1;
%         if ~isempty(i2_series_Civ1)
%             i2_civ1=i2_series_Civ1(ifield);
%         end
% 
%         j1=j1_series_Civ1(ifield);
% 
%         j2=j1;
%         if Check_j_Civ1
%             j2=j2_series_Civ1(ifield);
%         end
        

        %% apply a mask if requested
        if isfield(Param.ActionInput,'CheckMask') && Param.ActionInput.CheckMask
            if Check_j_Civ1
                j1=j1_series_Civ1(ifield);
            else
                j1=[];
            end
            MaskRootName=Param.ActionInput.Mask;
            NbSlice=[];
            if isfield(Param.ActionInput,'NbSlice')
                NbSlice=Param.ActionInput.NbSlice;
            end
            CheckVolumeScan=strcmp(NomTypeNc,'_1-2_1');
            maskname=get_mask_name(MaskRootName,i1_civ1,j1,NbSlice,CheckVolumeScan);
            Data.MaskName=maskname;
            if strcmp(maskoldname,maskname)% mask exist, not already read in civ1
                par_civ1.Mask=mask; %use mask already opened
            else
                if exist_file(maskname)
                    try
                        par_civ1.Mask=imread(maskname);%update the mask, an store it for future use
                    catch ME
                        if ~isempty(ME.message)
                            errormsg=['error reading input image: ' ME.message];
                            disp_uvmat('ERROR',errormsg,checkrun)
                            return
                        end
                    end
                else
                    par_civ1.Mask=[];
                    disp_uvmat('ERROR',[maskname ' does not exist'],checkrun);
                    return
                end
                mask=par_civ1.Mask;
                maskoldname=maskname;
            end
        end

        %% write global attributes
        for ilist=1:length(list_param)
            Data.(Civ1_param{5+ilist})=Param.ActionInput.Civ1.(list_param{ilist});
        end
%         if isfield( Data,'Civ1_Background')
%             Data.Background=backgroundname;% update with the relevant background used
%         end
        Data.ListGlobalAttribute=[Data.ListGlobalAttribute Civ1_param];
        Data.CivStage=1;

        %% calculate velocity data
        if strcmp(Param.RunMode,'cluster')
            [Data.X,Data.Y,Data.U,Data.V,Data.C,Data.FF,~, errormsg] = civ (par_civ1);% single processor used in cluster
        else
            [Data.X,Data.Y,Data.U,Data.V,Data.C,Data.FF,~,errormsg] = parciv (par_civ1);%use parfor loop
        end
        if ~isempty(errormsg)
            disp_uvmat('ERROR',errormsg,checkrun)
            return
        end
        time_civ1=toc(tstart_civ1);
    end

    %%%%%%%%%%%%%%%%%%%%%%%% Fix1 %%%%%%%%%%%%%%%%%%%%%%%%
    if Param.ActionInput.CheckFix1% if Fix1 is requested
        disp('detect_false1 started')
        list_param=fieldnames(Param.ActionInput.Fix1)';
        Fix1_param=regexprep(list_param,'^.+','Fix1_$0');% insert 'Fix1_' before  each string in ListFixParam
        if CivStageStart==2% if we use existing Civ1, read input data and remove previous data beyond Civ1

            [Data,~,~,errormsg]=nc2struct(ncfile_in);
            if ~isempty(errormsg)
                disp(errormsg)
                return
            end

        else
            Data.ListGlobalAttribute=[Data.ListGlobalAttribute Fix1_param];
        end

        %indicate the values of all the global attributes in the output data
        for ilist=1:length(list_param)
            Data.(Fix1_param{ilist})=Param.ActionInput.Fix1.(list_param{ilist});
        end

        Data.FF=uint8(detect_false(Param.ActionInput.Fix1,Data.C,Data.U,Data.V,Data.FF));
        Data.CivStage=2;
    end

    %%%%%%%%%%%%%%%%%%%%%%%% Patch1 %%%%%%%%%%%%%%%%%%%%%%%%
    if Param.ActionInput.CheckPatch1 % if Patch1 is requested
        disp('patch1 started')
        tstart_patch1=tic;
        Data.CivStage=3;% record the new state of processing
        % record the processing parameters of Patch1 as global attributes in the result nc file
        list_param=fieldnames(Param.ActionInput.Patch1)';
        list_param(strcmp('TestPatch1',list_param))=[];% remove 'TestPatch1' from the list of parameters
        Patch1_param=regexprep(list_param,'^.+','Patch1_$0');% insert 'Patch1_' before  each parameter name

        if CivStageStart==3% if we use existing Civ1, remove previous data beyond Civ1
            [Data,~,~,errormsg]=nc2struct(ncfile_in);
            if ~isempty(errormsg)
                disp(errormsg)
                return
            end
        else
            Data.ListGlobalAttribute=[Data.ListGlobalAttribute Patch1_param];
        end

        for ilist=1:length(list_param)
            Data.(Patch1_param{ilist})=Param.ActionInput.Patch1.(list_param{ilist});
        end
        if isempty(Data.FF)
            ind_good=1:numel(Data.X);
        else
            ind_good=find(Data.FF==0);
        end
        if isempty(ind_good)
            disp_uvmat('ERROR','all vectors of civ1 are bad, check input parameters' ,checkrun)
            return
        end

        % perform Patch calculation using the UVMAT fct 'filter_tps'
        [SubRange,NbCentres,Coord_tps,U_tps,V_tps,~,Ures, Vres,~,FFres]=...
            filter_tps([Data.X(ind_good),Data.Y(ind_good)],Data.U(ind_good),Data.V(ind_good),[],Data.Patch1_SubDomainSize,Data.Patch1_FieldSmooth,Data.Patch1_MaxDiff,checkrun);
        Data.U_smooth=Data.U;% false vectors kept unchanged
        Data.V_smooth=Data.V;
        Data.U_smooth(ind_good)=Ures;% take the interpolated (smoothed) velocity values for good vectors, keep civ1 data for the other
        Data.V_smooth(ind_good)=Vres;
        Data.FF(ind_good)=uint8(4*FFres);%set FF to value =4 for vectors eliminated by filter_tps
        time_patch1=toc(tstart_patch1);
        disp('patch1 performed')
    end

    %%%%%%%%%%%%%%%%%%%%%%%% Civ2 %%%%%%%%%%%%%%%%%%%%%%%%
    if Param.ActionInput.CheckCiv2%if Civ2 is requested
        disp('civ2 started')
        tstart_civ2=tic;
        Data.CivStage=4;
        list_param=(fieldnames(Param.ActionInput.Civ2))';
        list_param(strcmp('TestCiv2',list_param))=[];% remove the parameter TestCiv2 from the list
        Civ2_param=regexprep(list_param,'^.+','Civ2_$0');% insert 'Civ2_' before  each string in list_param
        Civ2_param=[{'Civ2_ImageA','Civ2_ImageB','Civ2_FrameIndexA','Civ2_FrameIndexB'} Civ2_param]; %insert the names of the two input images

        %% if we use existing Civ1, read  Civ1 data
        if CivStageStart==4
            [Data,~,errormsg]=read_civdata(ncfile_in,{},'*');
            if ~isempty(errormsg)
                disp(errormsg)
                return
            end
            Data.ListGlobalAttribute=[Data.ListGlobalAttribute {'InputGuessFile'}];
            Data.InputGuessFile=ncfile_in;
            % redo patch using the UVMAT fct 'filter_tps'
            ind_good=find(Data.FF==0);
            if isempty(ind_good)
                disp_uvmat('ERROR','all vectors of civ1 are bad, check input parameters' ,checkrun)
                return
            end
            [SubRange,NbCentres,Coord_tps,U_tps,V_tps,~,Ures, Vres,~,FFres]=...
                filter_tps([Data.X(ind_good),Data.Y(ind_good)],Data.U(ind_good),Data.V(ind_good),[],Data.Patch1_SubDomainSize,Data.Patch1_FieldSmooth,Data.Patch1_MaxDiff,checkrun);
            Data.U_smooth=Data.U;% false vectors kept unchanged
            Data.V_smooth=Data.V;
            Data.U_smooth(ind_good)=Ures;% take the interpolated (smoothed) velocity values for good vectors, keep civ1 data for the other
            Data.V_smooth(ind_good)=Vres;
            Data.FF(ind_good)=uint8(4*FFres);%set FF to value =4 for vectors eliminated by filter_tps
        end
        Data.ListGlobalAttribute=[Data.ListGlobalAttribute Civ2_param];%complement list of parameters to store in the output file


        %% get input data for civ2
        ind_frame_A_Civ2=i1_series_Civ2(ifield)-ind_beg:i1_series_Civ1(ifield)+ind_end;% list of first frame indices for the current rack of NbRack frames
        ind_frame_B_Civ2=i2_series_Civ2(ifield)-ind_beg:i2_series_Civ2(ifield)+ind_end;% list of second frame indices for the current rack
        ImageName_A_Civ2=cell(NbRack,1);%list of image names A
        ImageName_B_Civ2=cell(NbRack,1);%list of image names B
        FrameIndex_A_2=ones(NbRack,1);%list of frame indices inside file ImageName_A (for multimage files or movies)
        FrameIndex_B_2=ones(NbRack,1);
        if strcmp(Param.ActionInput.ListCompareMode,'displacement')
            ImageName_A_Civ2=ImageName_A;FrameIndex_A_Civ2=FrameIndex_A; ImageName_B_Civ2=ImageName_B;FrameIndex_B_Civ2=FrameIndex_B;
        else
            for ind_rack=1:NbRack
                if CheckRelabel
                    [RootFile,FrameIndex_A_2(ind_rack)]=index2filename(XmlData.FileSeries,ind_frame_A_Civ2(ind_rack),j1_series_Civ2(ifield),MaxIndex_j);
                    ImageName_A_Civ2{ind_rack}=fullfile(RootPath_Ima,SubDir_Ima,RootFile);
                    [RootFile,FrameIndex_B_2(ind_rack)]=index2filename(XmlData.FileSeries,ind_frame_B_Civ2(ind_rack),j1_series_Civ2(ifield),MaxIndex_j);
                    ImageName_B_Civ2{ind_rack}=fullfile(RootPath_Ima,SubDir_Ima,RootFile);
                else
                    RootName_Ima=fullfile(RootPath_Ima,SubDir_Ima,RootFile_Ima);
                    ImageName_A_Civ2{ind_rack}=fullfile_indices(RootName_Ima,FileExt_Ima,NomType_Ima,ind_frame_A_Civ2(ind_rack),[],j1_series_Civ2(ifield));
                    FrameIndex_A_2(ind_rack)=FrameIndex_A_Civ2(ifield);
                    ImageName_B_Civ2{ind_rack}=fullfile_indices(RootName_Ima,FileExt_Ima,NomType_Ima,ind_frame_B_Civ2(ind_rack),[],j2_series_Civ2(ifield));
                    FrameIndex_B_2(ind_rack)=FrameIndex_B_Civ2(ifield);
                end
            end
        end
        par_civ2=Param.ActionInput.Civ2;% get Civ2 parameters
        if isequal(ImageName_A_Civ2,ImageName_A) && isequal(FrameIndex_A_2,FrameIndex_A)
            par_civ2.ImageA=par_civ1.ImageA;
        else
            % get background image name if requested
            if isfield(Param.ActionInput,'CheckBackground') && Param.ActionInput.CheckBackground
                backgroundname=get_background_name(BkgndRootName,floor((i1_civ2+i2_civ2)/2),j1_civ2,NbSlice,CheckVolumeScan,IndexPeriod);
                Data.BackgroundName=backgroundname;
                if ~strcmp(backgroundoldname,backgroundname)% background image needs to be read
                    BackgroundImage=uint16(imread(backgroundname));%update the background, an store it for future use
                    backgroundoldname=backgroundname;% preserve the name for next iteration (to avoid reading the background image again)
                end
            end
            disp(ImageName_A_Civ2)
            [par_civ2.ImageA]=read_image_rack(ImageName_A_Civ2,FrameIndex_A_Civ2,FileInfo.Height,FileInfo.Width,FileType_Ima,BackgroundImage,Param);
            if  Param.ActionInput.CheckRescale && ~isempty(Param.ActionInput.Maxtanh)
                par_civ2.ImageA =Param.ActionInput.Maxtanh*tanh(double(par_civ2.ImageA)/Param.ActionInput.Maxtanh);
            end
        end
        if isequal(ImageName_B_Civ2,ImageName_B) && isequal(FrameIndex_B_2,FrameIndex_B)
            par_civ2.ImageB=par_civ1.ImageB;
        else
            if isfield(Param.ActionInput,'CheckBackground') && Param.ActionInput.CheckBackground
                backgroundname=get_background_name(BkgndRootName,floor((i1_civ2+i2_civ2)/2),j1_civ2,NbSlice,CheckVolumeScan,IndexPeriod);
                if ~strcmp(backgroundoldname,backgroundname)% background image needs to be read
                    BackgroundImage=uint16(imread(backgroundname));%update the background, an store it for future use
                    backgroundoldname=backgroundname;% preserve the name for next iteration (to avoid reading the background image again)
                end
            end
            disp(ImageName_B_Civ2)
            [par_civ2.ImageB]=read_image_rack(ImageName_B_Civ2,FrameIndex_B_Civ2,Npy,Npx,FileType_Ima,BackgroundImage,Param);
            if  Param.ActionInput.CheckRescale && ~isempty(Param.ActionInput.Maxtanh)
                par_civ2.ImageB =Param.ActionInput.Maxtanh*tanh(double(par_civ2.ImageB)/Param.ActionInput.Maxtanh);
            end
        end
        npy_ima=FileInfo.Height;
        npx_ima=FileInfo.Width;
        if ~(par_civ2.CheckGrid &&~isempty(par_civ2.Grid)) %automatic grid
            nbinterv_x=floor((npx_ima-1)/par_civ2.Dx);
            gridlength_x=nbinterv_x*par_civ2.Dx;
            minix=ceil((npx_ima-gridlength_x)/2);
            nbinterv_y=floor((npy_ima-1)/par_civ2.Dy);
            gridlength_y=nbinterv_y*par_civ2.Dy;
            miniy=ceil((npy_ima-gridlength_y)/2);
            [GridX,GridY]=meshgrid(minix:par_civ2.Dx:npx_ima-1,miniy:par_civ2.Dy:npy_ima-1);
            par_civ2.Grid=zeros(numel(GridX),2);
            par_civ2.Grid(:,1)=reshape(GridX,[],1);
            par_civ2.Grid(:,2)=reshape(GridY,[],1);% increases with array index
        end
        j1=1;
        if ~isempty(j1_series_Civ2)
            j1=j1_series_Civ2(ifield);
        end

        %% get displacement estimate from Civ1 as Shiftx and Shifty
        Shiftx=zeros(size(par_civ2.Grid,1),1);% initialise the shift expected from civ1 data
        Shifty=zeros(size(par_civ2.Grid,1),1);
        nbval=zeros(size(par_civ2.Grid,1),1);% nbre of interpolated values at each grid point (from the different patch subdomains)
        if par_civ2.CheckDeformation
            DUDX=zeros(size(par_civ2.Grid,1),1);
            DUDY=zeros(size(par_civ2.Grid,1),1);
            DVDX=zeros(size(par_civ2.Grid,1),1);
            DVDY=zeros(size(par_civ2.Grid,1),1);
        end
        NbSubDomain=size(SubRange,3);
        for isub=1:NbSubDomain% for each sub-domain of Patch1
            nbvec_sub=NbCentres(isub);% nbre of Civ vectors in the subdomain
            ind_sel=find(par_civ2.Grid(:,1)>=SubRange(1,1,isub) & par_civ2.Grid(:,1)<=SubRange(1,2,isub) &...
                par_civ2.Grid(:,2)>=SubRange(2,1,isub) & par_civ2.Grid(:,2)<=SubRange(2,2,isub));% grid points in the subdomain
            if ~isempty(ind_sel)
                epoints = par_civ2.Grid(ind_sel,:);% coordinates of interpolation sites (measurement grids)
                ctrs=Coord_tps(1:nbvec_sub,:,isub) ;%(=initial points) ctrs
                EM = tps_eval(epoints,ctrs);% thin plate spline (tps) coefficient
                CentreX=(SubRange(1,1,isub)+SubRange(1,2,isub))/2; %x posiion of the subdomain center
                CentreY=(SubRange(2,1,isub)+SubRange(2,2,isub))/2; %y posiion of the subdomain center
                xwidth=(SubRange(1,2,isub)-SubRange(1,1,isub))/pi;
                ywidth=(SubRange(2,2,isub)-SubRange(2,1,isub))/pi;
                x_dist=(epoints(:,1)-CentreX)/xwidth;
                y_dist=(epoints(:,2)-CentreY)/ywidth;
                weight=cos(x_dist).*cos(y_dist);%weighting fct =1 at the rectangle center and 0 at edge
                nbval(ind_sel)=nbval(ind_sel)+weight;% records the number of values for each interpolation point (in case of subdomain overlap)
                Shiftx(ind_sel)=Shiftx(ind_sel)+weight.*(EM*U_tps(1:nbvec_sub+3,isub));%velocity shift estimated by tps from civ1
                Shifty(ind_sel)=Shifty(ind_sel)+weight.*(EM*V_tps(1:nbvec_sub+3,isub));
                if par_civ2.CheckDeformation
                    [EMDX,EMDY] = tps_eval_dxy(epoints,ctrs);%2D matrix of distances between extrapolation points epoints and spline centres (=site points) ctrs
                    DUDX(ind_sel)=DUDX(ind_sel)+weight.*(EMDX*U_tps(1:nbvec_sub+3,isub));
                    DUDY(ind_sel)=DUDY(ind_sel)+weight.*(EMDY*U_tps(1:nbvec_sub+3,isub));
                    DVDX(ind_sel)=DVDX(ind_sel)+weight.*(EMDX*V_tps(1:nbvec_sub+3,isub));
                    DVDY(ind_sel)=DVDY(ind_sel)+weight.*(EMDY*V_tps(1:nbvec_sub+3,isub));
                end
            end
        end
        Shiftx(nbval>0)=Shiftx(nbval>0)./nbval(nbval>0);
        Shifty(nbval>0)=Shifty(nbval>0)./nbval(nbval>0);

        %% introduce mask
        if Param.ActionInput.CheckMask && ~isempty(Param.ActionInput.Mask)

            MaskRootName=Param.ActionInput.Mask;
            %             NbSlice=[];
            %             if isfield(par_civ2,'NbSlice')
            %                 NbSlice=par_civ2.NbSlice;
            %             end
            CheckVolumeScan=strcmp(NomTypeNc,'_1-2_1');
            maskname=get_mask_name(MaskRootName,i1_civ2,j1,NbSlice,CheckVolumeScan);

            if strcmp(maskoldname,maskname)% mask exist, not already read in civ1
                par_civ2.Mask=mask; %use mask already opened
            else
                if exist_file(maskname)
                    try
                        par_civ2.Mask=imread(maskname);%update the mask, an store it for future use
                    catch ME
                        if ~isempty(ME.message)
                            errormsg=['error reading input image: ' ME.message];
                            disp_uvmat('ERROR',errormsg,checkrun)
                            return
                        end
                    end
                else
                    par_civ2.Mask=[];
                    disp_uvmat('ERROR',[maskname ' does not exist'],checkrun);
                    return
                end
                mask=par_civ2.Mask;
                maskoldname=maskname;
            end
        end

        %% get civ2 correlation parameters
        if strcmp(Param.ActionInput.ListCompareMode,'displacement')
            Civ2_Dt=1;
        else
            Civ2_Dt=Time(j2_civ2+1,i2_civ2+1)-Time(j1_civ2+1,i1_civ2+1);
        end
        par_civ2.SearchBoxShift=zeros(size(par_civ2.Grid));
        par_civ2.SearchBoxShift(:,1)=(Civ2_Dt/Data.Dt)*Shiftx;%rescale the shift in case of Dt different for Civ1 and Civ2
        par_civ2.SearchBoxShift(:,2)=(Civ2_Dt/Data.Dt)*Shifty;
        Data.Dt=Civ2_Dt; %record Civ2_Dt as Data.Dt

        if par_civ2.CheckDeformation
            par_civ2.DUDX(nbval>0)=DUDX(nbval>0)./nbval(nbval>0);
            par_civ2.DUDY(nbval>0)=DUDY(nbval>0)./nbval(nbval>0);
            par_civ2.DVDX(nbval>0)=DVDX(nbval>0)./nbval(nbval>0);
            par_civ2.DVDY(nbval>0)=DVDY(nbval>0)./nbval(nbval>0);
        end

        %% calculate velocity data
        if strcmp(Param.RunMode,'cluster')
            [Data.X,Data.Y,Data.U,Data.V,Data.C,Data.FF,~, errormsg] = civ (par_civ2);% single processor used in cluster
        else
            [Data.X,Data.Y,Data.U,Data.V,Data.C,Data.FF,~, errormsg] = parciv (par_civ2);%use parfor loop
        end

        %% indicate the values of all the global attributes in the output data
        if exist('ImageName_A_Civ2','var')
            Data.Civ2_ImageA=strjoin(ImageName_A_Civ2,'\n');
            Data.Civ2_ImageB=strjoin(ImageName_B_Civ2,'\n');
             if ~isequal(FrameIndex_A_2,ones(NbRack,1))
            Data.Civ2_FrameIndexA=FrameIndex_A_2;
             end
             if ~isequal(FrameIndex_B_2,ones(NbRack,1))
            Data.Civ2_FrameIndexB=FrameIndex_B_2;     
             end
            Time2=mean(Time(j2_civ2+1,i2_civ1-ind_beg+1:i2_civ1+ind_end+1));%Time of the second images, averaged along the sliding series
            if strcmp(Param.ActionInput.ListCompareMode,'displacement')
                Data.Time=Time2;% the Time is the Time of the second image, averaged along the sliding series
                Data.Dt=1;% Time interval is 1, to yield displacement instead of velocity=displacement/Dt at reading
            else
                Time1=mean(Time(j1_civ2+1,i1_civ1-ind_beg+1:i1_civ1+ind_end+1));
                Data.Time=0.5*(Time1+Time2);% the Time is the Time at the middle of the image pair
                Data.Dt=Time2-Time1;  % Dt to record in the outfile file, may be later overrid by Civ2
            end
        end
        for ilist=1:length(list_param)
            Data.(Civ2_param{4+ilist})=Param.ActionInput.Civ2.(list_param{ilist});
        end
        if isfield( Data,'Civ2_Background')
            Data.Civ2_Background=backgroundname;% update with the relevant background used
        end

        disp('civ2 performed')
        time_civ2=toc(tstart_civ2);
    end

    %% Fix2
    if Param.ActionInput.CheckFix2 % if Fix2 computation is requested
        disp('detect_false2 started')
        list_param=fieldnames(Param.ActionInput.Fix2)';
        Fix2_param=regexprep(list_param,'^.+','Fix2_$0');% insert 'Fix1_' before  each string in ListFixParam
        %indicate the values of all the global attributes in the output data
        for ilist=1:length(list_param)
            Data.(Fix2_param{ilist})=Param.ActionInput.Fix2.(list_param{ilist});
        end
        Data.ListGlobalAttribute=[Data.ListGlobalAttribute Fix2_param];
        Data.FF=uint8(detect_false(Param.ActionInput.Fix2,Data.C,Data.U,Data.V,Data.FF));
        Data.CivStage=Data.CivStage+1;
    end

    %% Patch2
    if Param.ActionInput.CheckPatch2 % if Patch2 computation is requested

        disp('patch2 started')
        tstart_patch2=tic;
        list_param=fieldnames(Param.ActionInput.Patch2)';
        list_param(strcmp('TestPatch2',list_param))=[];% remove the parameter TestCiv1 from the list
        Patch2_param=regexprep(list_param,'^.+','Patch2_$0');% insert 'Fix1_' before  each string in ListFixParam
        %indicate the values of all the global attributes in the output data
        for ilist=1:length(list_param)
            Data.(Patch2_param{ilist})=Param.ActionInput.Patch2.(list_param{ilist});
        end
        Data.ListGlobalAttribute=[Data.ListGlobalAttribute Patch2_param];

        if isempty(Data.FF)
            ind_good=1:numel(Data.X);
        else
            ind_good=find(Data.FF==0);
        end
        if isempty(ind_good)
            disp_uvmat('ERROR','all vectors of civ2 are bad, check input parameters' ,checkrun)
            return
        end

        [Civ_SubRange,Civ_NbCentres,Civ_Coord_tps,Civ_U_tps,Civ_V_tps,~,Ures,Vres,~,FFres]=...
            filter_tps([Data.X(ind_good) Data.Y(ind_good)],Data.U(ind_good),Data.V(ind_good),[],Data.Patch2_SubDomainSize,Data.Patch2_FieldSmooth,Data.Patch2_MaxDiff,checkrun);
        Data.U_smooth=Data.U;% keep the false vectors unchanged
        Data.V_smooth=Data.V;
        Data.U_smooth(ind_good)=Ures;
        Data.V_smooth(ind_good)=Vres;
        Data.FF(ind_good)=uint8(4*FFres);
        Data.CivStage=Data.CivStage+1;
        time_patch2=toc(tstart_patch2);
        disp('patch2 performed')
    end

    %% write result in a netcdf file
    Data.ListVarName={'X','Y','U','V','C','FF'};%  cell array containing the names of the fields to record
    Data.VarDimName={'nb_vec','nb_vec','nb_vec','nb_vec','nb_vec','nb_vec'};
    Data.VarAttribute{1}.Role='coord_x';
    Data.VarAttribute{1}.scale_factor=1;% allow reading as double real
    Data.VarAttribute{2}.Role='coord_y';
    Data.VarAttribute{2}.scale_factor=1;% allow reading as double real
    Data.VarAttribute{3}.Role='vector_x';
    Data.VarAttribute{3}.scale_factor=1/inv_scale_factor;
    Data.VarAttribute{4}.Role='vector_y';
    Data.VarAttribute{4}.scale_factor=1/inv_scale_factor;
    Data.VarAttribute{5}.Role='ancillary';
    Data.VarAttribute{5}.scale_factor=1/100;%scla factor for correlation
    Data.VarAttribute{6}.Role='errorflag';
    Data.X=uint16(Data.X);
    Data.Y=uint16(Data.Y);
    Data.U=int16(inv_scale_factor*Data.U);
    Data.V=int16(inv_scale_factor*Data.V);
    Data.C=uint8(100*Data.C);
    Data.FF=uint8(Data.FF);
    % add smoothed field if ptch is done
    if isfield(Data,'U_smooth')
        nbvar=6;
        Data.ListVarName=[Data.ListVarName {'U_smooth','V_smooth'}];
        Data.VarDimName=[Data.VarDimName {'nb_vec','nb_vec'}];
        Data.VarAttribute{nbvar+1}.Role='vector_x';
        Data.VarAttribute{nbvar+1}.scale_factor=1/inv_scale_factor;
        Data.VarAttribute{nbvar+2}.Role='vector_y';
        Data.VarAttribute{nbvar+2}.scale_factor=1/inv_scale_factor;
        Data.U_smooth=int16(inv_scale_factor*Data.U_smooth);
        Data.V_smooth=int16(inv_scale_factor*Data.V_smooth);
    end
    errormsg=struct2nc(ncfile_out,Data);
    if isempty(errormsg)
        disp([ncfile_out ' written'])
    else
        disp(errormsg)
    end
    time_total=toc(tstart);
    disp(['ellapsed time ' num2str(time_total/60,2) ' minutes'])
    disp(['time civ1 ' num2str(time_civ1,2) ' s'])
    disp(['time patch1 ' num2str(time_patch1,2) ' s'])
    disp(['time civ2 ' num2str(time_civ2,2) ' s'])
    disp(['time patch2 ' num2str(time_patch2,2) ' s'])
    if exist('time_input','var')
        disp(['time image reading ' num2str(time_input,2) ' s'])
        disp(['time other ' num2str((time_total-time_civ1-time_patch1-time_civ2-time_patch2),2) ' s'])
    end
end



%------------------------------------------------------------------------
% --- determine the list of index pairs of processing file
function [i1_series,i2_series,j1_series,j2_series,NomTypeNc]=...
        find_pair_indices(str_civ,i_series,j_series,MinIndex_j,MaxIndex_j)
    %------------------------------------------------------------------------
    i1_series=i_series;% set of first image indexes
    i2_series=i_series;
    j1_series=j_series;%ones(size(i_series));% set of first image numbers
    j2_series=j_series;%ones(size(i_series));
    r=regexp(str_civ,'^\D(?<ind>[i|j])=( -| )(?<num1>\d+)\|(?<num2>\d+)','names');
    if ~isempty(r)
        mode=['D' r.ind];
        ind1=str2num(r.num1);
        ind2=str2num(r.num2);
    else
        mode='j1-j2';
        r=regexp(str_civ,'^j= (?<num1>[a-z])-(?<num2>[a-z])','names');
        if ~isempty(r)
            NomTypeNc='_1ab';
        else
            r=regexp(str_civ,'^j= (?<num1>[A-Z])-(?<num2>[A-Z])','names');
            if ~isempty(r)
                NomTypeNc='_1AB';
            else
                r=regexp(str_civ,'^j= (?<num1>\d+)-(?<num2>\d+)','names');
                if ~isempty(r)
                    NomTypeNc='_1_1-2';
                end
            end
        end
        if isempty(r)
            display('wrong pair mode input option')
        else
            ind1=stra2num(r.num1);
            ind2=stra2num(r.num2);
        end
    end
    switch mode
        case 'Di'
            i1_series=i_series-ind1;% set of first image numbers
            i2_series=i_series+ind2;
            %check_bounds=i1_series<MinIndex_i | i2_series>MaxIndex_i;
            if isempty(j_series)||isequal(MinIndex_j,MaxIndex_j)
                NomTypeNc='_1-2';
            else
                j1_series=j_series;
                j2_series=j_series;
                NomTypeNc='_1-2_1';
            end
        case 'Dj'
            j1_series=j_series-ind1;
            j2_series=j_series+ind2;
            %check_bounds=j1_series<MinIndex_j | j2_series>MaxIndex_j;
            NomTypeNc='_1_1-2';
        otherwise %bursts
            i1_series=i_series(1,:);% do not sweep the j index
            i2_series=i_series(1,:);
            j1_series=ind1*ones(1,size(i_series,2));% j index is fixed by pair choice
            j2_series=ind2*ones(1,size(i_series,2));
            %check_bounds=zeros(size(i1_series));% no limitations due to min-max indices
    end

%------------------------------------------------------------------------
% --- set the flag for false vectors
function FF=detect_false(Param,C,U,V,FFIn)
FF=FFIn;%default, good vectors
% FF=1, for correlation max at edge, not set in this function
% FF=2, for too small correlation
% FF=3, for velocity outside bounds
% FF=4 for exclusion by difference with the smoothed field, set by call to function filter_tps

if isfield (Param,'MinCorr')
    FF(C<Param.MinCorr & FFIn==0)=2;
end
if (isfield(Param,'MinVel')&&~isempty(Param.MinVel))||(isfield (Param,'MaxVel')&&~isempty(Param.MaxVel))
    Umod= U.*U+V.*V;
    if isfield (Param,'MinVel')&&~isempty(Param.MinVel)
        U2Min=Param.MinVel*Param.MinVel;
        FF(Umod<U2Min & FFIn==0)=3;
    end
    if isfield (Param,'MaxVel')&&~isempty(Param.MaxVel)
        U2Max=Param.MaxVel*Param.MaxVel;
        FF(Umod>U2Max & FFIn==0)=3;
    end
end


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function [ImageMatrix]=read_image_rack(ImageName,FrameIndex,Npy,Npx,FileType_Ima,BackgroundImage,Param)
NbRack=size(ImageName,1);
ImageMatrix=zeros(Npy,Npx,NbRack);% initialise the image rack
for ind_rack=1:NbRack
    if  ~exist_file(ImageName{ind_rack})
        disp([ImageName{ind_rack} ' missing'])
        return
    end
    ImageMatrix(:,:,ind_rack) = read_image(ImageName{ind_rack},FileType_Ima,[],FrameIndex(ind_rack));
   
    if ~isempty(BackgroundImage)
        ImageMatrix(:,:,ind_rack)=ImageMatrix(:,:,ind_rack)-double(BackgroundImage);% it will be set to 0 if background > image
    end
end






