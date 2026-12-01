%'update_calib_marker': draw in the current uvmat image display a circle around the point defined by the input coordinates Coord 
%--------------------------------------------------------------------------
function update_calib_marker( Coord)

%% read config on uvmat
huvmat=findobj(allchild(0),'Name','uvmat');%find the current uvmat interface handle
hhuvmat=guidata(huvmat);
hhh=findobj(hhuvmat.PlotAxes,'Tag','calib_marker');
if numel(Coord)<5
    if ~isempty(hhh)
        delete(hhh)%delete the circle marker in case of no valid input
    end
    return
end
menu=get(hhuvmat.TransformName,'String');
choice=get(hhuvmat.TransformName,'Value');
option='';
if iscell(menu)
    option=menu{choice};
end

%% read appropriate coordinates (px or phys) in the table ListCoord
if isequal(option,'phys') % use phys coord
    XCoord=Coord(1);
    YCoord=Coord(2);
elseif isempty(option)% use coord in pixels
    XCoord=Coord(4);
    YCoord=Coord(5);
else
    msgbox_uvmat('ERROR','the choice in menu_coord of uvmat must be blank or phys ')
    return
end

%% adjust the plot limits if needed
xlim=get(hhuvmat.PlotAxes,'XLim');
ylim=get(hhuvmat.PlotAxes,'YLim');
ind_range=max(abs(xlim(2)-xlim(1)),abs(ylim(end)-ylim(1)))/25;%defines the size of the circle marker
check_xlim=0;
if XCoord>xlim(2)
    xlim=xlim+XCoord-xlim(2)+ind_range;% translate plot limit
    check_xlim=1;
elseif XCoord<xlim(1)
    xlim=xlim-XCoord+xlim(1)-ind_range;% translate plot limit
    check_xlim=1;
end
if check_xlim
    set(hhuvmat.PlotAxes,'XLim',xlim);
    set(hhuvmat.num_MaxX,'String',num2str(xlim(2)));
    set(hhuvmat.num_MinX,'String',num2str(xlim(1)));
end
check_ylim=0;
if YCoord>ylim(2)
    ylim=ylim+YCoord-ylim(2)+ind_range;% translate plot limit
    check_ylim=1;
elseif YCoord<ylim(1)
    ylim=ylim-YCoord+ylim(1)-ind_range;% translate plot limit
    check_ylim=1;
end
if check_ylim
    set(hhuvmat.PlotAxes,'YLim',ylim);
    set(hhuvmat.num_MaxY,'String',num2str(ylim(2)));
    set(hhuvmat.num_MinY,'String',num2str(ylim(1)));
end

%% plot a circle around the selected point
if isempty(hhh)
    set(0,'CurrentFig',huvmat)
    set(huvmat,'CurrentAxes',hhuvmat.PlotAxes)
    rectangle('Curvature',[1 1],...
        'Position',[XCoord-ind_range/2 YCoord-ind_range/2 ind_range ind_range],'EdgeColor','m',...
        'LineStyle','-','Tag','calib_marker');
else
    set(hhh,'Position',[XCoord-ind_range/2 YCoord-ind_range/2 ind_range ind_range])
end
