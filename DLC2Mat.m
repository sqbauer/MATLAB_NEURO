function DLC_Output = DLC2Mat(csvFilePath)
% Read DLC output
% read csv to get the info in first two rows with bodypart names
Tfirstrows = readtable(csvFilePath,"FileType","spreadsheet",VariableNamingRule="preserve",UseExcel=false);
Tfirstrows = Tfirstrows(1:2,:);

% Get list of bodyparts and whether it is x, y, or likelihood from csv
bodypartList = split(table2array(Tfirstrows(1,:)),',');
coordList = split(table2array(Tfirstrows(2,:)),',');

% Read csv into table
T = readtable(csvFilePath);

% Convert table to structure 
Tstruct = table2struct(T);

% Extract fieldnames of structure to loop over
fn = fieldnames(Tstruct);

% Loop over fieldnames and create new structure with data from all fields
% and set fieldnames in new structure as bodyparts and whether it is its
% corresponding x, y, or likelihood value
for ifn = 1:length(fn)
    newFieldName = [cell2mat(bodypartList(ifn)),'_',cell2mat(coordList(ifn))];
    newFieldName = replace(newFieldName,'-','_');
    DLC_Output.(newFieldName) = [Tstruct.(fn{ifn})];
end
end