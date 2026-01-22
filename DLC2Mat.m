function dlc = DLC2Mat(csvFilePath, varargin)
% DLC2Mat  Convert a DeepLabCut (DLC) CSV output file into a MATLAB struct.
%
%   dlc = DLC2Mat(csvFilePath)
%   dlc = DLC2Mat(csvFilePath, 'ReturnTable', true)
%
% DESCRIPTION
%   Reads a DLC CSV (typically exported with a 3-row header: scorer/bodypart/coord)
%   and returns a struct with one field per bodypart-coordinate combination:
%       e.g., dlc.pawRF_x, dlc.pawRF_y, dlc.pawRF_likelihood
%
%   Field names are sanitized to be valid MATLAB identifiers.
%
% INPUT
%   csvFilePath (char/string): path to DLC CSV file.
%
% NAME-VALUE OPTIONS
%   'ReturnTable' (logical, default=false)
%       If true, returns a table instead of struct (useful for analysis pipelines).
%
% OUTPUT
%   dlc (struct or table): DLC data indexed by frame (rows).
%
% ASSUMPTIONS / COMPATIBILITY
%   - Supports common DLC "standard CSV" with multi-row header.
%   - If the file does not have a recognizable DLC header, the function errors.
%
% AUTHOR
%   Staf Bauer
%   Add affiliation / lab / contact here if you want.
%
% LICENSE
%   Choose a license for GitHub (MIT/BSD/GPL). Put it in a LICENSE file.
%
% CITATION
%   If you use this code, please cite: <your DOI / paper / GitHub URL>.
%
% Version: 1.0.0  (2026-01-22)

% ------------------------- Parse inputs -------------------------
p = inputParser;
p.addRequired('csvFilePath', @(x) (ischar(x) || isstring(x)) && strlength(string(x))>0);
p.addParameter('ReturnTable', false, @(x) islogical(x) && isscalar(x));
p.parse(csvFilePath, varargin{:});
csvFilePath = string(p.Results.csvFilePath);

if ~isfile(csvFilePath)
    error('DLC2Mat:FileNotFound', 'File not found: %s', csvFilePath);
end

% ------------------------- Read header robustly -------------------------
% DLC CSVs often have 3 header rows:
%   row1: scorer
%   row2: bodyparts
%   row3: coords (x,y,likelihood)
fid = fopen(csvFilePath, 'r');
if fid < 0
    error('DLC2Mat:FileOpenFailed', 'Could not open file: %s', csvFilePath);
end

cleanupObj = onCleanup(@() fclose(fid));

header1 = fgetl(fid);
header2 = fgetl(fid);
header3 = fgetl(fid);

if ~ischar(header1) || ~ischar(header2) || ~ischar(header3)
    error('DLC2Mat:BadHeader', 'File is too short or not a valid DLC CSV: %s', csvFilePath);
end

% Split header lines into cells (CSV header is comma-separated)
h1 = strsplit(header1, ',');
h2 = strsplit(header2, ',');
h3 = strsplit(header3, ',');

% Heuristic check: DLC coord row contains x/y/likelihood
coordsLower = lower(string(h3));
looksLikeDLC = any(coordsLower == "x") && any(coordsLower == "y");
if ~looksLikeDLC
    error('DLC2Mat:NotDLC', ...
        'Header does not look like a standard DeepLabCut CSV (missing x/y coords).');
end

% Some DLC exports have an initial index column (e.g., "frame" or empty)
% Data columns start from column 2 in many cases; we detect numeric column count later.

% ------------------------- Read data -------------------------
% Now read the numeric part using readtable, skipping the 3 header lines.
opts = detectImportOptions(csvFilePath, 'NumHeaderLines', 3);
opts.VariableNamingRule = "preserve";
T = readtable(csvFilePath, opts);

% If there is a first column that is just frame index, keep it but don't treat it as bodypart.
% Determine how many header columns correspond to data columns:
nDataCols = width(T);
nHeaderCols = numel(h2);

% Align header length with table width:
% Some files include the frame column in headers; some don't. We'll try to match by trimming.
if nHeaderCols ~= nDataCols
    % If header has one extra leading column, drop it.
    if nHeaderCols == nDataCols + 1
        h2 = h2(2:end);
        h3 = h3(2:end);
    % If table has one extra leading column, assume it's an index and drop it from T for DLC fields.
    elseif nDataCols == nHeaderCols + 1
        T_index = T(:,1);
        T = T(:,2:end);
        nDataCols = width(T);
    else
        error('DLC2Mat:HeaderMismatch', ...
            'Header/data column mismatch. Header cols=%d, data cols=%d. File: %s', ...
            nHeaderCols, nDataCols, csvFilePath);
    end
end

bodyparts = string(h2);
coords    = string(h3);

% ------------------------- Build output -------------------------
if p.Results.ReturnTable
    % Return a table with cleaned variable names
    newNames = strings(1, nDataCols);
    for k = 1:nDataCols
        newNames(k) = makeValidField(bodyparts(k) + "_" + coords(k));
    end
    T.Properties.VariableNames = cellstr(newNames);
    dlc = T;
    return;
end

% Return struct: each field is an Nx1 vector
dlc = struct();
for k = 1:nDataCols
    fieldName = makeValidField(bodyparts(k) + "_" + coords(k));
    dlc.(fieldName) = T{:, k};
end

end

% ------------------------- Helper -------------------------
function name = makeValidField(raw)
% makeValidField  Convert arbitrary DLC labels into valid MATLAB identifiers.
raw = string(raw);
raw = replace(raw, "-", "_");
raw = replace(raw, " ", "_");
raw = regexprep(raw, "[^A-Za-z0-9_]", ""); % remove weird chars
name = matlab.lang.makeValidName(raw, 'ReplacementStyle', 'underscore');
end
