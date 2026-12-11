function [ListPath, ListSubdir,ListDataSeries]=read_browsedata (AppData)
ListPath={}; ListSubdir={};
SourceDir=AppData.SourceDir.Value;
ListExp=AppData.ListExperiments.Value;
ListDevices=AppData.ListDevices.Value;
ListDataSeries=AppData.DataSeries.Data;
DataIndices=AppData.DataSeries.Selection;

if ~AppData.CheckMultiselect.Value
    ListPath=fullfile(SourceDir,regexprep(AppData.ListExperiments.Value,'^\+/',''));
    ListSubdir=regexprep(AppData.ListDevices.Value,'^\+/','');
    if isempty(DataIndices)
        ListDataSeries='';
    else
        ListDataSeries=AppData.DataSeries.Data{DataIndices,1};
    end
else
    if isempty(DataIndices)
        ListDataSeries={};
    else
        ListDataSeries=ListDataSeries(DataIndices,1);
    end
    NbExp=0; % counter of the number of experiments set by the GUI browse_data
    for iexp=1:numel(ListExp)
        if ~isempty(regexp(ListExp{iexp},'^\+/', 'once'))% if it is a folder
            for idevice=1:numel(ListDevices)
                if ~isempty(regexp(ListDevices{idevice},'^\+/', 'once'))% if it is a folder
                    if isempty(ListDataSeries)

                        NbExp=NbExp+1;
                        lpath= fullfile(SourceDir,regexprep(ListExp{iexp},'^\+/',''),...
                            regexprep(ListDevices{idevice},'^\+/',''));
                        ListPath{NbExp}=lpath;
                        ListSubdir{NbExp}='';
                    else
                        for isubdir=1:numel(ListDataSeries)
                            if ~isempty(regexp(ListDataSeries{isubdir},'^\+/', 'once'))% if it is a folder
                                lpath= fullfile(SourceDir,regexprep(ListExp{iexp},'^\+/',''),...
                                    regexprep(ListDevices{idevice},'^\+/',''));
                                ldir= regexprep(ListDataSeries{isubdir},'^\+/','');
                                if exist(fullfile(lpath,ldir),'dir')
                                    NbExp=NbExp+1;
                                    ListPath{NbExp}=lpath;
                                    ListSubdir{NbExp}=ldir;
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    ListPath=ListPath';
    ListSubdir=ListSubdir';
end