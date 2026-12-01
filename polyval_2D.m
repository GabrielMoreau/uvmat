function f=polyval_2D(coeff,coord_x,coord_y)
f=NaN;%default
% xCenter = mean(coord_x); yCenter = mean(coord_y);
% xScale = std(coord_x,1); yScale = std(coord_y,1);
% xCenter=xy_scale(1);yCenter=xy_scale(2);xScale=xy_scale(3);yScale=xy_scale(4);
% U = (coord_x-xCenter)/xScale;
% V = (coord_y-yCenter)/yScale;

[Npy,Npx]=size(coord_x);
coord_x=reshape(coord_x,Npx*Npy,1);
coord_y=reshape(coord_y,Npx*Npy,1);
NbCoeff=numel(coeff);
switch NbCoeff
    case {1,2,3}
        degree=1;
    case  {4,5,6}
        degree=2;
    case {7,8,9,10}
        degree=3;
    case {11,12,13,14,15}
        degree=4;
    otherwise
        disp('input coeff array not valid')
        return
end
% fct PolyTerm of Eletta:
if NbCoeff<(degree+1)*(degree+2)/2
    coeff(NbCoeff+1:(degree+1)*(degree+2)/2)=0;
end
    A = zeros(numel(coord_x),(degree+1)*(degree+2)/2);
    k = 0;
    for total = 0:degree
        for i = total:-1:0
            j = total-i;
            k = k+1;
            A(:,k) = coord_x.^i .* coord_y.^j;
        end
    end 
    f=A*coeff';
    f=reshape(f,Npy,Npx);


  

