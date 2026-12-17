unit uSystem;

{$mode objfpc}{$H+}

interface

function FindTortoiseGitProc: string;
function FindGitExe(const ATortoiseGitProc: string): string;
function LaunchTortoiseCommand(const ATortoiseGitProc, ARepoPath,
  ACommand: string; out AError: string): Boolean;
function GetAutoStart: Boolean;
procedure SetAutoStart(AEnable: Boolean; const AExePath: string);
function OpenFolder(const APath: string): Boolean;
function IsGitRepoDir(const APath: string): Boolean;

implementation

uses
  Classes, SysUtils, Windows, Registry, ShellApi;

const
  RUN_KEY = 'Software\Microsoft\Windows\CurrentVersion\Run';
  APP_RUN_NAME = 'gitob';
  TORTOISE_KEY = 'SOFTWARE\TortoiseGit';

function Utf8ToWide(const S: string): UnicodeString;
var
  Len: Integer;
begin
  if S = '' then
    Exit('');
  Len := MultiByteToWideChar(CP_UTF8, 0, PChar(S), Length(S), nil, 0);
  SetLength(Result, Len);
  if Len > 0 then
    MultiByteToWideChar(CP_UTF8, 0, PChar(S), Length(S), PWideChar(Result), Len);
end;

function WideToUtf8(const S: UnicodeString): string;
var
  Len: Integer;
begin
  if S = '' then
    Exit('');
  Len := WideCharToMultiByte(CP_UTF8, 0, PWideChar(S), Length(S), nil, 0, nil,
    nil);
  SetLength(Result, Len);
  if Len > 0 then
    WideCharToMultiByte(CP_UTF8, 0, PWideChar(S), Length(S), PChar(Result),
      Len, nil, nil);
end;

function GetEnv(const AName: string): string;
var
  WName, WValue: UnicodeString;
  Buf: array[0..32767] of WideChar;
  Len: DWORD;
begin
  WName := Utf8ToWide(AName);
  Len := GetEnvironmentVariableW(PWideChar(WName), @Buf[0], Length(Buf));
  if Len = 0 then
    Exit('');
  SetLength(WValue, Len);
  Move(Buf[0], WValue[1], Len * SizeOf(WideChar));
  Result := WideToUtf8(WValue);
end;

function SearchPathDir(const AFileName: string): string;
var
  PathEnv: string;
begin
  Result := '';
  PathEnv := GetEnv('PATH');
  if PathEnv <> '' then
    Result := FileSearch(AFileName, PathEnv);
  if (Result <> '') and not FileExists(Result) then
    Result := '';
end;

function ReadTortoiseProcFromRegistry(ARoot: HKEY): string;
var
  Reg: TRegistry;
begin
  Result := '';
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := ARoot;
    try
      if Reg.OpenKeyReadOnly(TORTOISE_KEY) then
      begin
        if Reg.ValueExists('ProcPath') then
          Result := Reg.ReadString('ProcPath');
        Reg.CloseKey;
      end;
    except
      Result := '';
    end;
  finally
    Reg.Free;
  end;
end;

function FindTortoiseGitProc: string;
var
  Candidate: string;

  function Check(const APath: string): Boolean;
  begin
    Result := (APath <> '') and FileExists(APath);
    if Result then
      Candidate := APath;
  end;

begin
  Result := '';
  Candidate := '';

  if Check(ReadTortoiseProcFromRegistry(HKEY_LOCAL_MACHINE)) then
    Exit(Candidate);
  if Check(ReadTortoiseProcFromRegistry(HKEY_CURRENT_USER)) then
    Exit(Candidate);

  if Check(IncludeTrailingPathDelimiter(GetEnv('ProgramFiles')) +
    'TortoiseGit\bin\TortoiseGitProc.exe') then
    Exit(Candidate);
  if Check(IncludeTrailingPathDelimiter(GetEnv('ProgramFiles(x86)')) +
    'TortoiseGit\bin\TortoiseGitProc.exe') then
    Exit(Candidate);

  if Check(SearchPathDir('TortoiseGitProc.exe')) then
    Exit(Candidate);
end;

function FindGitExe(const ATortoiseGitProc: string): string;
var
  Dir: string;

  function Check(const APath: string): Boolean;
  begin
    Result := (APath <> '') and FileExists(APath);
  end;

begin
  Result := '';

  if ATortoiseGitProc <> '' then
  begin
    Dir := ExtractFilePath(ATortoiseGitProc);
    if Check(Dir + 'git.exe') then
      Exit(Dir + 'git.exe');
    if Check(ExtractFilePath(ExcludeTrailingPathDelimiter(Dir)) + 'git.exe') then
      Exit(ExtractFilePath(ExcludeTrailingPathDelimiter(Dir)) + 'git.exe');
  end;

  Result := SearchPathDir('git.exe');
  if Result <> '' then
    Exit;

  if Check(IncludeTrailingPathDelimiter(GetEnv('ProgramFiles')) +
    'Git\cmd\git.exe') then
    Exit(IncludeTrailingPathDelimiter(GetEnv('ProgramFiles')) +
      'Git\cmd\git.exe');
  if Check(IncludeTrailingPathDelimiter(GetEnv('ProgramFiles')) +
    'Git\bin\git.exe') then
    Exit(IncludeTrailingPathDelimiter(GetEnv('ProgramFiles')) +
      'Git\bin\git.exe');
  if Check(IncludeTrailingPathDelimiter(GetEnv('ProgramFiles(x86)')) +
    'Git\cmd\git.exe') then
    Exit(IncludeTrailingPathDelimiter(GetEnv('ProgramFiles(x86)')) +
      'Git\cmd\git.exe');
  if Check(IncludeTrailingPathDelimiter(GetEnv('LOCALAPPDATA')) +
    'Programs\Git\cmd\git.exe') then
    Exit(IncludeTrailingPathDelimiter(GetEnv('LOCALAPPDATA')) +
      'Programs\Git\cmd\git.exe');
end;

function LaunchTortoiseCommand(const ATortoiseGitProc, ARepoPath,
  ACommand: string; out AError: string): Boolean;
var
  Params: string;
  WExe, WParams: UnicodeString;
  Res: HInst;
begin
  Result := False;
  AError := '';
  if (ATortoiseGitProc = '') or not FileExists(ATortoiseGitProc) then
  begin
    AError := 'TortoiseGitProc.exe was not found.';
    Exit;
  end;
  if not DirectoryExists(ARepoPath) then
  begin
    AError := 'Repository folder does not exist: ' + ARepoPath;
    Exit;
  end;

  Params := Format('/command:%s /path:"%s"', [ACommand, ARepoPath]);
  WExe := Utf8ToWide(ATortoiseGitProc);
  WParams := Utf8ToWide(Params);
  Res := ShellExecuteW(0, 'open', PWideChar(WExe), PWideChar(WParams), nil,
    SW_SHOWNORMAL);
  if Res <= 32 then
  begin
    AError := Format('Failed to start TortoiseGit (error %d).', [PtrInt(Res)]);
    Exit;
  end;
  Result := True;
end;

function GetAutoStart: Boolean;
var
  Reg: TRegistry;
begin
  Result := False;
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    try
      if Reg.OpenKeyReadOnly(RUN_KEY) then
      begin
        Result := Reg.ValueExists(APP_RUN_NAME);
        Reg.CloseKey;
      end;
    except
      Result := False;
    end;
  finally
    Reg.Free;
  end;
end;

procedure SetAutoStart(AEnable: Boolean; const AExePath: string);
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    try
      if Reg.OpenKey(RUN_KEY, True) then
      begin
        if AEnable then
          Reg.WriteString(APP_RUN_NAME, '"' + AExePath + '"')
        else if Reg.ValueExists(APP_RUN_NAME) then
          Reg.DeleteValue(APP_RUN_NAME);
        Reg.CloseKey;
      end;
    except
      { ignore registry errors; not fatal }
    end;
  finally
    Reg.Free;
  end;
end;

function OpenFolder(const APath: string): Boolean;
var
  WPath: UnicodeString;
  Res: HInst;
begin
  Result := False;
  if not DirectoryExists(APath) then
    Exit;
  WPath := Utf8ToWide(APath);
  Res := ShellExecuteW(0, 'open', PWideChar(WPath), nil, nil, SW_SHOWNORMAL);
  Result := Res > 32;
end;

function IsGitRepoDir(const APath: string): Boolean;
var
  GitPath: string;
begin
  Result := False;
  if not DirectoryExists(APath) then
    Exit;
  GitPath := IncludeTrailingPathDelimiter(APath) + '.git';
  Result := DirectoryExists(GitPath) or FileExists(GitPath);
end;

end.
