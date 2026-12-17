unit uGitStatus;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TRepoState = (rsClean, rsDirty, rsUnpushed, rsError);

  TRepoStatus = record
    Path: string;
    Name: string;
    Branch: string;
    Detached: Boolean;
    Initial: Boolean;
    HasUpstream: Boolean;
    NoUpstream: Boolean;
    Ahead: Integer;
    Behind: Integer;
    Staged: Integer;
    Unstaged: Integer;
    Untracked: Integer;
    Conflicted: Integer;
    ErrorMsg: string;
    State: TRepoState;
    CheckedAt: TDateTime;
  end;

  TRepoStatusArray = array of TRepoStatus;

  TStringArray = array of string;

function InitRepoStatus(const APath: string): TRepoStatus;
procedure ParsePorcelainV2(const AText: string; var AStatus: TRepoStatus);
function EvaluateRepo(const AGitExe, ARepoPath: string; AIgnoreUntracked: Boolean; ATimeoutMs: Cardinal = 4000): TRepoStatus;
function RepoStatusText(const AStatus: TRepoStatus): string;
function RepoBranchText(const AStatus: TRepoStatus): string;
function OverallState(const AStatuses: TRepoStatusArray): TRepoState;
function OverallNeedsAttention(const AStatuses: TRepoStatusArray): Integer;
function RunCapture(const AExe: string; const AParams: TStringArray; ATimeoutMs: Cardinal; out AOutput: string; out AExitCode: Integer): Boolean;

implementation

uses
  Process, Windows;

function InitRepoStatus(const APath: string): TRepoStatus;
begin
  Result := Default(TRepoStatus);
  Result.Path := APath;
  Result.Name := ExtractFileName(ExcludeTrailingPathDelimiter(APath));
  if Result.Name = '' then
    Result.Name := APath;
  Result.State := rsClean;
  Result.CheckedAt := Now;
end;

function RunCapture(const AExe: string; const AParams: TStringArray;
  ATimeoutMs: Cardinal; out AOutput: string; out AExitCode: Integer): Boolean;
var
  P: TProcess;
  Buf: array of Byte;
  N, I: Integer;
  Chunk: string;
  Start: QWord;
  TimedOut: Boolean;

  procedure DrainOutput;
  begin
    while P.Output.NumBytesAvailable > 0 do
    begin
      N := P.Output.Read(Buf[0], Length(Buf));
      if N <= 0 then
        Break;
      SetLength(Chunk, N);
      Move(Buf[0], Chunk[1], N);
      AOutput := AOutput + Chunk;
    end;
  end;

begin
  Result := False;
  AOutput := '';
  AExitCode := -1;
  if (AExe = '') or not FileExists(AExe) then
    Exit;

  P := TProcess.Create(nil);
  try
    P.Executable := AExe;
    for I := 0 to High(AParams) do
      P.Parameters.Add(AParams[I]);
    P.Options := [poUsePipes, poNoConsole, poStderrToOutPut];
    try
      P.Execute;
    except
      on E: Exception do
      begin
        AOutput := E.Message;
        Exit;
      end;
    end;

    SetLength(Buf, 8192);
    Start := GetTickCount64;
    TimedOut := False;
    while True do
    begin
      DrainOutput;
      if not P.Running then
      begin
        DrainOutput;
        Break;
      end;
      if (ATimeoutMs > 0) and (GetTickCount64 - Start > ATimeoutMs) then
      begin
        TimedOut := True;
        P.Terminate(1);
        Break;
      end;
      Sleep(5);
    end;

    if TimedOut then
    begin
      if AOutput <> '' then
        AOutput := AOutput + LineEnding;
      AOutput := AOutput + 'git timed out';
      Exit;
    end;

    P.WaitOnExit;
    AExitCode := P.ExitStatus;
    Result := True;
  finally
    P.Free;
  end;
end;

procedure ParsePorcelainV2(const AText: string; var AStatus: TRepoStatus);
var
  Lines: TStringList;
  I, P: Integer;
  Line, Key, Value, XY: string;

  procedure HandleBranchLine(const ABody: string);
  var
    Sp: Integer;
  begin
    Sp := Pos(' ', ABody);
    if Sp = 0 then
    begin
      Key := ABody;
      Value := '';
    end
    else
    begin
      Key := Copy(ABody, 1, Sp - 1);
      Value := Copy(ABody, Sp + 1, MaxInt);
    end;

    if Key = 'branch.oid' then
    begin
      AStatus.Initial := Value = '(initial)';
    end
    else if Key = 'branch.head' then
    begin
      if Value = '(detached)' then
      begin
        AStatus.Detached := True;
        AStatus.Branch := '';
      end
      else
        AStatus.Branch := Value;
    end
    else if Key = 'branch.upstream' then
    begin
      AStatus.HasUpstream := True;
    end
    else if Key = 'branch.ab' then
    begin
      { format: +A -B }
      if (Length(Value) > 2) and (Value[1] = '+') then
      begin
        P := Pos(' -', Value);
        if P > 0 then
        begin
          AStatus.Ahead := StrToIntDef(Copy(Value, 2, P - 2), 0);
          AStatus.Behind := StrToIntDef(Copy(Value, P + 2, MaxInt), 0);
        end;
      end;
    end;
  end;

begin
  AStatus.Detached := False;
  AStatus.Initial := False;
  AStatus.HasUpstream := False;
  AStatus.NoUpstream := False;
  AStatus.Ahead := 0;
  AStatus.Behind := 0;
  AStatus.Staged := 0;
  AStatus.Unstaged := 0;
  AStatus.Untracked := 0;
  AStatus.Conflicted := 0;
  AStatus.Branch := '';

  Lines := TStringList.Create;
  try
    Lines.Text := AText;
    for I := 0 to Lines.Count - 1 do
    begin
      Line := Lines[I];
      if Line = '' then
        Continue;
      if Copy(Line, 1, 2) = '# ' then
      begin
        HandleBranchLine(Copy(Line, 3, MaxInt));
        Continue;
      end;
      case Line[1] of
        '1', '2':
          begin
            XY := Copy(Line, 3, 2);
            if (Length(XY) = 2) then
            begin
              if XY[1] <> '.' then
                Inc(AStatus.Staged);
              if XY[2] <> '.' then
                Inc(AStatus.Unstaged);
            end;
          end;
        'u':
          Inc(AStatus.Conflicted);
        '?':
          Inc(AStatus.Untracked);
        '!':
          ; { ignored, not counted }
      end;
    end;
  finally
    Lines.Free;
  end;

  AStatus.NoUpstream := (not AStatus.Detached) and (not AStatus.Initial) and
    (not AStatus.HasUpstream);

  if (AStatus.Staged + AStatus.Unstaged + AStatus.Untracked + AStatus.Conflicted) > 0 then
    AStatus.State := rsDirty
  else if (AStatus.Ahead > 0) or AStatus.NoUpstream then
    AStatus.State := rsUnpushed
  else
    AStatus.State := rsClean;
end;

function FirstLine(const AText: string): string;
var
  P: Integer;
begin
  Result := Trim(AText);
  P := Pos(#10, Result);
  if P > 0 then
    Result := Trim(Copy(Result, 1, P - 1));
  P := Pos(#13, Result);
  if P > 0 then
    Result := Trim(Copy(Result, 1, P - 1));
end;

function EvaluateRepo(const AGitExe, ARepoPath: string;
  AIgnoreUntracked: Boolean; ATimeoutMs: Cardinal): TRepoStatus;
var
  Params: TStringArray;
  OutText, Msg: string;
  ExitCode: Integer;
begin
  Result := InitRepoStatus(ARepoPath);
  Result.CheckedAt := Now;

  if not DirectoryExists(ARepoPath) then
  begin
    Result.ErrorMsg := 'Path not found';
    Result.State := rsError;
    Exit;
  end;

  if (AGitExe = '') or not FileExists(AGitExe) then
  begin
    Result.ErrorMsg := 'git.exe not found';
    Result.State := rsError;
    Exit;
  end;

  SetLength(Params, 7);
  Params[0] := '-C';
  Params[1] := ARepoPath;
  Params[2] := '-c';
  Params[3] := 'core.quotepath=false';
  Params[4] := 'status';
  Params[5] := '--porcelain=v2';
  Params[6] := '--branch';
  if AIgnoreUntracked then
  begin
    SetLength(Params, 8);
    Params[7] := '--untracked-files=no';
  end;

  if not RunCapture(AGitExe, Params, ATimeoutMs, OutText, ExitCode) then
  begin
    Msg := FirstLine(OutText);
    if Msg = '' then
      Msg := 'git failed to run';
    Result.ErrorMsg := Msg;
    Result.State := rsError;
    Exit;
  end;

  if ExitCode <> 0 then
  begin
    Msg := FirstLine(OutText);
    if Pos('not a git repository', LowerCase(Msg)) > 0 then
      Msg := 'Not a Git repository'
    else if Msg = '' then
      Msg := 'git exit code ' + IntToStr(ExitCode);
    Result.ErrorMsg := Msg;
    Result.State := rsError;
    Exit;
  end;

  ParsePorcelainV2(OutText, Result);
end;

function RepoStatusText(const AStatus: TRepoStatus): string;
var
  Parts: string;
  TotalChanges: Integer;

  procedure AddPart(const S: string);
  begin
    if Parts <> '' then
      Parts := Parts + ', ';
    Parts := Parts + S;
  end;

begin
  case AStatus.State of
    rsError:
      Result := AStatus.ErrorMsg;
    rsUnpushed:
      begin
        if AStatus.NoUpstream then
          Result := 'No upstream'
        else
          Result := Format('%d unpushed', [AStatus.Ahead]);
        Parts := '';
        if AStatus.Staged > 0 then
          AddPart(Format('%d staged', [AStatus.Staged]));
        if AStatus.Unstaged > 0 then
          AddPart(Format('%d unstaged', [AStatus.Unstaged]));
        if AStatus.Untracked > 0 then
          AddPart(Format('%d untracked', [AStatus.Untracked]));
        if AStatus.Conflicted > 0 then
          AddPart(Format('%d conflict', [AStatus.Conflicted]));
        if Parts <> '' then
          Result := Result + ' + ' + Parts;
      end;
    rsDirty:
      begin
        Parts := '';
        if AStatus.Staged > 0 then
          AddPart(Format('%d staged', [AStatus.Staged]));
        if AStatus.Unstaged > 0 then
          AddPart(Format('%d unstaged', [AStatus.Unstaged]));
        if AStatus.Untracked > 0 then
          AddPart(Format('%d untracked', [AStatus.Untracked]));
        if AStatus.Conflicted > 0 then
          AddPart(Format('%d conflict', [AStatus.Conflicted]));
        TotalChanges := AStatus.Staged + AStatus.Unstaged + AStatus.Untracked +
          AStatus.Conflicted;
        if TotalChanges = 1 then
          Result := Format('%d change: %s', [TotalChanges, Parts])
        else
          Result := Format('%d changes: %s', [TotalChanges, Parts]);
      end;
    rsClean:
      begin
        Result := 'Clean';
        if AStatus.Behind > 0 then
          Result := Result + Format(' (%d behind)', [AStatus.Behind]);
      end;
  end;
end;

function RepoBranchText(const AStatus: TRepoStatus): string;
begin
  if AStatus.State = rsError then
    Result := '-'
  else if AStatus.Detached then
    Result := '(detached)'
  else if AStatus.Initial then
    Result := AStatus.Branch + ' (no commits)'
  else if AStatus.Branch <> '' then
    Result := AStatus.Branch
  else
    Result := '-';
end;

function OverallState(const AStatuses: TRepoStatusArray): TRepoState;
var
  I: Integer;
  HasUnpushed, HasError: Boolean;
begin
  HasUnpushed := False;
  HasError := False;
  for I := 0 to High(AStatuses) do
  begin
    case AStatuses[I].State of
      rsDirty:
        Exit(rsDirty);
      rsUnpushed:
        HasUnpushed:= True;
      rsError:
        HasError := True;
      rsClean:
        ;
    end;
  end;
  if HasUnpushed then
    Result := rsUnpushed
  else if HasError then
    Result := rsError
  else
    Result := rsClean;
end;

function OverallNeedsAttention(const AStatuses: TRepoStatusArray): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(AStatuses) do
    if AStatuses[I].State in [rsDirty, rsUnpushed] then
      Inc(Result);
end;

end.
