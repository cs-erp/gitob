unit uConfig;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TAppConfig = class
  private
    FFileName: string;
  public
    PollInterval: Integer;
    Notifications: Boolean;
    AutoStart: Boolean;
    IgnoreUntracked: Boolean;
    Repos: TStringList;
    constructor Create(const AFileName: string = '');
    destructor Destroy; override;
    procedure Load;
    procedure Save;
    function AddRepo(const APath: string): Boolean;
    procedure RemoveRepo(AIndex: Integer);
    function IndexOfRepo(const APath: string): Integer;
    property FileName: string read FFileName;
  end;

function DefaultConfigFileName: string;
function NormalizeRepoPath(const APath: string): string;

implementation

uses
  IniFiles;

const
  DEF_POLL_INTERVAL = 15;
  MIN_POLL_INTERVAL = 5;
  MAX_POLL_INTERVAL = 300;

function NormalizeRepoPath(const APath: string): string;
begin
  Result := Trim(APath);
  if Result = '' then
    Exit;
  Result := ExcludeTrailingPathDelimiter(Result);
  { Keep drive root like D:\ intact }
  if Length(Result) = 2 then
  begin
    if Result[2] = ':' then
      Result := Result + PathDelim;
  end;
end;

function DefaultConfigFileName: string;
var
  AppData: string;
begin
  AppData := GetEnvironmentVariable('APPDATA');
  if AppData <> '' then
    Result := IncludeTrailingPathDelimiter(AppData) + 'gitob' + PathDelim +
      'gitob.ini'
  else
    Result := ChangeFileExt(ParamStr(0), '.ini');
end;

{ TAppConfig }

constructor TAppConfig.Create(const AFileName: string);
begin
  inherited Create;
  if AFileName <> '' then
    FFileName := AFileName
  else
    FFileName := DefaultConfigFileName;
  PollInterval := DEF_POLL_INTERVAL;
  Notifications := False;
  AutoStart := False;
  IgnoreUntracked := True;
  Repos := TStringList.Create;
  Repos.CaseSensitive := False;
  Repos.Duplicates := dupIgnore;
end;

destructor TAppConfig.Destroy;
begin
  Repos.Free;
  inherited Destroy;
end;

procedure TAppConfig.Load;
var
  Ini: TIniFile;
  I, Count, Interval: Integer;
  P: string;
begin
  PollInterval := DEF_POLL_INTERVAL;
  Notifications := False;
  AutoStart := False;
  IgnoreUntracked := True;
  Repos.Clear;

  if not FileExists(FFileName) then
    Exit;

  Ini := TIniFile.Create(FFileName);
  try
    Interval := Ini.ReadInteger('General', 'PollInterval', DEF_POLL_INTERVAL);
    if Interval < MIN_POLL_INTERVAL then
      Interval := MIN_POLL_INTERVAL;
    if Interval > MAX_POLL_INTERVAL then
      Interval := MAX_POLL_INTERVAL;
    PollInterval := Interval;
    Notifications := Ini.ReadBool('General', 'Notifications', False);
    AutoStart := Ini.ReadBool('General', 'AutoStart', False);
    IgnoreUntracked := Ini.ReadBool('General', 'IgnoreUntracked', True);
    Count := Ini.ReadInteger('General', 'RepoCount', 0);
    if Count < 0 then
      Count := 0;
    for I := 0 to Count - 1 do
    begin
      P := NormalizeRepoPath(Ini.ReadString('Repo' + IntToStr(I), 'Path', ''));
      if (P <> '') and (IndexOfRepo(P) < 0) then
        Repos.Add(P);
    end;
  finally
    Ini.Free;
  end;
end;

procedure TAppConfig.Save;
var
  Ini: TIniFile;
  I: Integer;
begin
  ForceDirectories(ExtractFilePath(FFileName));
  if FileExists(FFileName) then
    DeleteFile(FFileName);
  Ini := TIniFile.Create(FFileName);
  try
    Ini.WriteInteger('General', 'PollInterval', PollInterval);
    Ini.WriteBool('General', 'Notifications', Notifications);
    Ini.WriteBool('General', 'AutoStart', AutoStart);
    Ini.WriteBool('General', 'IgnoreUntracked', IgnoreUntracked);
    Ini.WriteInteger('General', 'RepoCount', Repos.Count);
    for I := 0 to Repos.Count - 1 do
      Ini.WriteString('Repo' + IntToStr(I), 'Path', Repos[I]);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

function TAppConfig.IndexOfRepo(const APath: string): Integer;
var
  I: Integer;
  Norm: string;
begin
  Norm := NormalizeRepoPath(APath);
  for I := 0 to Repos.Count - 1 do
    if SameText(NormalizeRepoPath(Repos[I]), Norm) then
      Exit(I);
  Result := -1;
end;

function TAppConfig.AddRepo(const APath: string): Boolean;
var
  Norm: string;
begin
  Norm := NormalizeRepoPath(APath);
  if Norm = '' then
    Exit(False);
  if IndexOfRepo(Norm) >= 0 then
    Exit(False);
  Repos.Add(Norm);
  Result := True;
end;

procedure TAppConfig.RemoveRepo(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex < Repos.Count) then
    Repos.Delete(AIndex);
end;

end.
