unit uMain;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, Menus, ExtCtrls,
  ComCtrls, StdCtrls, Windows,
  uGitStatus, uConfig, uSystem, uIcons, uSettings;

type

  { TfrmMain }

  TfrmMain = class(TForm)
    FBtnExit: TButton;
    TrayIcon: TTrayIcon;
    TrayMenu: TPopupMenu;
    RepoMenu: TPopupMenu;
    Timer: TTimer;
    PostActionTimer: TTimer;
    FStatusBar: TStatusBar;
    FTopPanel: TPanel;
    FBtnAdd: TButton;
    FBtnRemove: TButton;
    FBtnRefresh: TButton;
    FBtnCommit: TButton;
    FBtnPush: TButton;
    FBtnOpen: TButton;
    FBtnSettings: TButton;
    FListView: TListView;
    ImageList: TImageList;
    procedure FBtnExitClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure TrayDblClick(Sender: TObject);
    procedure BuildTrayMenu(Sender: TObject);
    procedure BuildRepoContextMenu(Sender: TObject);
    procedure TimerTick(Sender: TObject);
    procedure PostActionTimerTick(Sender: TObject);
    procedure ListViewSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ListViewDblClick(Sender: TObject);
    procedure ListViewMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure BtnAddClick(Sender: TObject);
    procedure BtnRemoveClick(Sender: TObject);
    procedure BtnRefreshClick(Sender: TObject);
    procedure BtnCommitClick(Sender: TObject);
    procedure BtnPushClick(Sender: TObject);
    procedure BtnOpenClick(Sender: TObject);
    procedure BtnSettingsClick(Sender: TObject);
    procedure MenuAddClick(Sender: TObject);
    procedure MenuRefreshClick(Sender: TObject);
    procedure MenuPushAllClick(Sender: TObject);
    procedure MenuPauseClick(Sender: TObject);
    procedure MenuSettingsClick(Sender: TObject);
    procedure MenuManagerClick(Sender: TObject);
    procedure MenuExitClick(Sender: TObject);
    procedure MenuRepoCommitClick(Sender: TObject);
    procedure MenuRepoPushClick(Sender: TObject);
    procedure MenuRepoPullClick(Sender: TObject);
    procedure MenuRepoSyncClick(Sender: TObject);
    procedure MenuRepoLogClick(Sender: TObject);
    procedure MenuRepoRevertClick(Sender: TObject);
    procedure MenuRepoStatusClick(Sender: TObject);
    procedure MenuRepoOpenClick(Sender: TObject);
    procedure MenuRepoRemoveClick(Sender: TObject);
  private
    FConfig: TAppConfig;
    FStatuses: TRepoStatusArray;
    FPrevState: array of TRepoStates;
    FPrevAttention: array of Boolean;
    FHasChecked: Boolean;
    FTortoiseProc: string;
    FGitExe: string;
    FFullyQuit: Boolean;
    FPaused: Boolean;
    FCurrentTrayState: TRepoStates;
    FHasTrayState: Boolean;
    procedure FillRepoMenu(AParent: TMenuItem; ARootMenu: TMenu;
      AIndex: Integer);
    function CreateMenuItem(AParent: TMenuItem; ARootMenu: TMenu;
      const ACaption: string; AOnClick: TNotifyEvent = nil; ATag: PtrInt = 0;
      AEnabled: Boolean = True): TMenuItem;
    function NewMenuItem(AParent: TMenuItem; const ACaption: string;
      AOnClick: TNotifyEvent = nil; ATag: PtrInt = 0;
      AEnabled: Boolean = True): TMenuItem;
    function SelectedRepoIndex: Integer;
    function SummaryText: string;
    function BuildTrayHint: string;
    procedure AddRepository;
    procedure RemoveRepository(AIndex: Integer);
    procedure CheckRepos(ANotify: Boolean);
    procedure UpdateListView;
    procedure UpdateTray;
    procedure UpdateButtons;
    procedure UpdateStatusBar;
    procedure ShowBalloon(const ATitle, AHint: string; AFlag: TBalloonFlags);
    procedure LaunchRepoCommand(AIndex: Integer; const ACommand: string);
    function PushRepo(AIndex: Integer; out AError: string): Boolean;
    procedure PushAllRepos;
    procedure ApplyConfigChanges;
    procedure ShowManager;
  public
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.lfm}

{ TfrmMain }

procedure TfrmMain.FormCreate(Sender: TObject);
var
  aIcon: TIcon;
begin
  FConfig := TAppConfig.Create;
  FConfig.Load;
  FTortoiseProc := FindTortoiseGitProc;
  FGitExe := FindGitExe(FTortoiseProc);

  aIcon := TIcon.Create;
  try
    GetIcon(ImageList, 0, aIcon, clWhite);
    TrayIcon.Icon.Assign(aIcon);
    GetIcon(ImageList, 0, aIcon, StateColors(rsDirty));
    ImageList.AddIcon(aIcon);
    GetIcon(ImageList, 0, aIcon, StateColors(rsUnpushed));
    ImageList.AddIcon(aIcon);
    GetIcon(ImageList, 0, aIcon, StateColors(rsError));
    ImageList.AddIcon(aIcon);
  finally
    aIcon.Free;
  end;
  FCurrentTrayState := [];
  FHasTrayState := True;
  TrayIcon.Visible := True;

  Icon.Assign(Application.Icon);

  if FConfig.AutoStart then
    SetAutoStart(True, ParamStr(0));

  CheckRepos(False);

  Timer.Interval := FConfig.PollInterval * 1000;
  Timer.Enabled := True;

  if FTortoiseProc = '' then
    Application.MessageBox(
      'TortoiseGitProc.exe was not found on this system.' + LineEnding +
      'gitob will keep watching repositories, but Commit/Push actions are disabled.' +
      LineEnding + LineEnding +
      'Please install TortoiseGit to enable those actions.',
      'gitob', MB_ICONWARNING or MB_OK);
end;

procedure TfrmMain.FBtnExitClick(Sender: TObject);
begin
  FFullyQuit := True;
  Close;
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  Timer.Enabled := False;
  PostActionTimer.Enabled := False;
  TrayIcon.Visible := False;
  FConfig.Free;
end;

function TfrmMain.CreateMenuItem(AParent: TMenuItem; ARootMenu: TMenu;
  const ACaption: string; AOnClick: TNotifyEvent; ATag: PtrInt;
  AEnabled: Boolean): TMenuItem;
begin
  Result := TMenuItem.Create(Self);
  Result.Caption := ACaption;
  Result.OnClick := AOnClick;
  Result.Tag := ATag;
  Result.Enabled := AEnabled;
  if AParent = nil then
    ARootMenu.Items.Add(Result)
  else
    AParent.Add(Result);
end;

function TfrmMain.NewMenuItem(AParent: TMenuItem; const ACaption: string;
  AOnClick: TNotifyEvent; ATag: PtrInt; AEnabled: Boolean): TMenuItem;
begin
  Result := CreateMenuItem(AParent, TrayMenu, ACaption, AOnClick, ATag,
    AEnabled);
end;

function TfrmMain.SummaryText: string;
var
  I, UnpushedCount, DirtyCount, ErrorCount: Integer;
  Parts: string;

  procedure AddPart(const S: string);
  begin
    if Parts <> '' then
      Parts := Parts + ', ';
    Parts := Parts + S;
  end;

begin
  if FConfig.Repos.Count = 0 then
    Exit('No repositories watched');
  UnpushedCount := 0;
  DirtyCount := 0;
  ErrorCount := 0;
  for I := 0 to High(FStatuses) do
  begin
    if rsUnpushed in FStatuses[I].State then
      Inc(UnpushedCount);
    if rsDirty in FStatuses[I].State then
      Inc(DirtyCount);
    if rsError in FStatuses[I].State then
      Inc(ErrorCount);
  end;
  Parts := '';
  if UnpushedCount > 0 then
    AddPart(Format('%d unpushed', [UnpushedCount]));
  if DirtyCount > 0 then
    AddPart(Format('%d uncommitted', [DirtyCount]));
  if ErrorCount > 0 then
    AddPart(Format('%d errors', [ErrorCount]));
  if Parts = '' then
    Result := 'All clean'
  else
    Result := Parts;
end;

function TfrmMain.BuildTrayHint: string;
var
  I: Integer;
begin
  Result := 'gitob - ' + SummaryText;
  for I := 0 to High(FStatuses) do
  begin
    if (FStatuses[I].State * [rsDirty, rsUnpushed, rsError]) <> [] then
      Result := Result + #13#10 + FStatuses[I].Name + ': ' +
        RepoStatusText(FStatuses[I]);
  end;
  if Length(Result) > 120 then
    Result := Copy(Result, 1, 120);
end;

procedure TfrmMain.BuildTrayMenu(Sender: TObject);
var
  I: Integer;
  Header, RepoItem, SubItem: TMenuItem;
  HasTortoise: Boolean;
begin
  TrayMenu.Items.Clear;
  HasTortoise := FTortoiseProc <> '';

  Header := NewMenuItem(nil, 'gitob - ' + SummaryText, nil, 0, False);
  Header.Default := True;

  NewMenuItem(nil, '-');

  if not HasTortoise then
    NewMenuItem(nil, 'TortoiseGit not found - commit/push disabled', nil, 0, False);

  if FConfig.Repos.Count = 0 then
  begin
    NewMenuItem(nil, 'No repositories - use "Add repository..."', nil, 0, False);
  end
  else
  begin
    for I := 0 to FConfig.Repos.Count - 1 do
    begin
      RepoItem := NewMenuItem(nil,
        Format('%s  -  %s', [FConfig.Repos[I],
          RepoStatusText(FStatuses[I])]));
      RepoItem.Tag := I;
      FillRepoMenu(RepoItem, TrayMenu, I);
    end;
  end;

  NewMenuItem(nil, '-');
  NewMenuItem(nil, 'Add repository...', @MenuAddClick);
  NewMenuItem(nil, 'Refresh now', @MenuRefreshClick);
  NewMenuItem(nil, 'Push all', @MenuPushAllClick, 0,
    (FConfig.Repos.Count > 0) and (FGitExe <> ''));
  SubItem := NewMenuItem(nil, 'Pause watching', @MenuPauseClick);
  SubItem.Checked := FPaused;
  NewMenuItem(nil, 'Settings...', @MenuSettingsClick);
  NewMenuItem(nil, 'Open manager', @MenuManagerClick);
  NewMenuItem(nil, '-');
  NewMenuItem(nil, 'Exit', @MenuExitClick);
end;

procedure TfrmMain.FillRepoMenu(AParent: TMenuItem; ARootMenu: TMenu;
  AIndex: Integer);
var
  HasTortoise: Boolean;
begin
  HasTortoise := FTortoiseProc <> '';
  CreateMenuItem(AParent, ARootMenu,
    Format('Branch: %s  |  %s', [RepoBranchText(FStatuses[AIndex]),
      RepoStatusText(FStatuses[AIndex])]), nil, 0, False);
  CreateMenuItem(AParent, ARootMenu, 'Path: ' + FStatuses[AIndex].Path,
    nil, 0, False);
  CreateMenuItem(AParent, ARootMenu, '-');
  CreateMenuItem(AParent, ARootMenu, 'Commit...', @MenuRepoCommitClick,
    AIndex, HasTortoise);
  CreateMenuItem(AParent, ARootMenu, 'Push...', @MenuRepoPushClick,
    AIndex, HasTortoise);
  CreateMenuItem(AParent, ARootMenu, 'Pull...', @MenuRepoPullClick,
    AIndex, HasTortoise);
  CreateMenuItem(AParent, ARootMenu, 'Sync...', @MenuRepoSyncClick,
    AIndex, HasTortoise);
  CreateMenuItem(AParent, ARootMenu, 'Log...', @MenuRepoLogClick,
    AIndex, HasTortoise);
  CreateMenuItem(AParent, ARootMenu, 'Revert...', @MenuRepoRevertClick,
    AIndex, HasTortoise);
  CreateMenuItem(AParent, ARootMenu, 'Repo status...', @MenuRepoStatusClick,
    AIndex, HasTortoise);
  CreateMenuItem(AParent, ARootMenu, '-');
  CreateMenuItem(AParent, ARootMenu, 'Open folder', @MenuRepoOpenClick,
    AIndex, True);
  CreateMenuItem(AParent, ARootMenu, 'Remove from watch',
    @MenuRepoRemoveClick, AIndex, True);
end;

procedure TfrmMain.BuildRepoContextMenu(Sender: TObject);
var
  Idx: Integer;
begin
  RepoMenu.Items.Clear;
  Idx := SelectedRepoIndex;
  if Idx < 0 then
    Exit;
  FillRepoMenu(nil, RepoMenu, Idx);
end;

procedure TfrmMain.TimerTick(Sender: TObject);
begin
  if FPaused then
    Exit;
  CheckRepos(True);
end;

procedure TfrmMain.PostActionTimerTick(Sender: TObject);
begin
  PostActionTimer.Enabled := False;
  if not FPaused then
    CheckRepos(False);
end;

function TfrmMain.SelectedRepoIndex: Integer;
begin
  Result := FListView.ItemIndex;
  if (Result < 0) or (Result >= FConfig.Repos.Count) then
    Result := -1;
end;

procedure TfrmMain.CheckRepos(ANotify: Boolean);
var
  NewStatuses: TRepoStatusArray;
  I, Count: Integer;
  Msg: string;
  Flag: TBalloonFlags;
  PrevState: TRepoStates;
  IsAttention: Boolean;
  WasChecked: Boolean;
begin
  Count := FConfig.Repos.Count;
  NewStatuses := nil;
  SetLength(NewStatuses, Count);
  for I := 0 to Count - 1 do
    NewStatuses[I] := EvaluateRepo(FGitExe, FConfig.Repos[I], FConfig.IgnoreUntracked);

  WasChecked := FHasChecked;
  Msg := '';
  Flag := bfWarning;

  if WasChecked and ANotify and FConfig.Notifications then
  begin
    for I := 0 to Count - 1 do
    begin
      IsAttention := (NewStatuses[I].State * [rsDirty, rsUnpushed]) <> [];
      if not IsAttention then
        Continue;
      if I < Length(FPrevState) then
        PrevState := FPrevState[I]
      else
        PrevState := [];
      if (I >= Length(FPrevAttention)) or (not FPrevAttention[I]) or
        (PrevState <> NewStatuses[I].State) then
      begin
        if Msg <> '' then
          Msg := Msg + #13#10;
        Msg := Msg + NewStatuses[I].Name + ': ' +
          RepoStatusText(NewStatuses[I]);
        if rsUnpushed in NewStatuses[I].State then
          Flag := bfError;
      end;
    end;
  end;

  SetLength(FPrevState, Count);
  SetLength(FPrevAttention, Count);
  for I := 0 to Count - 1 do
  begin
    FPrevState[I] := NewStatuses[I].State;
    FPrevAttention[I] := ([rsDirty, rsUnpushed] * NewStatuses[I].State) <> [];
  end;

  FStatuses := NewStatuses;
  FHasChecked := True;

  UpdateListView;
  UpdateTray;
  UpdateButtons;
  UpdateStatusBar;

  if Msg <> '' then
    ShowBalloon('gitob', Msg, Flag);
end;

procedure TfrmMain.UpdateListView;
var
  I, Sel: Integer;
  Item: TListItem;
  ImgIndex: Integer;
begin
  Sel := FListView.ItemIndex;
  FListView.Items.BeginUpdate;
  try
    FListView.Items.Clear;
    for I := 0 to High(FStatuses) do
    begin
      Item := FListView.Items.Add;
      Item.Caption := FStatuses[I].Name;
      Item.SubItems.Add(RepoBranchText(FStatuses[I]));
      Item.SubItems.Add(RepoStatusText(FStatuses[I]));
      Item.SubItems.Add(FStatuses[I].Path);
      ImgIndex := StateImageIndex(FStatuses[I].State);
      Item.ImageIndex := ImgIndex;
    end;
  finally
    FListView.Items.EndUpdate;
  end;
  if (Sel >= 0) and (Sel < FListView.Items.Count) then
    FListView.ItemIndex := Sel;
end;

procedure TfrmMain.UpdateTray;
var
  State: TRepoStates;
  aIcon: TIcon;
begin
  State := OverallState(FStatuses);
  if (not FHasTrayState) or (State <> FCurrentTrayState) then
  begin
    aIcon := TIcon.Create;
    try
      GetIcon(ImageList, 0, aIcon, StateColor(State), rsUnpushed in State, clRed);
      TrayIcon.Icon.Assign(aIcon);
    finally
      aIcon.Free;
    end;
    FCurrentTrayState := State;
    FHasTrayState := True;
  end;
  TrayIcon.Hint := BuildTrayHint;
end;

procedure TfrmMain.UpdateButtons;
var
  HasSel: Boolean;
  HasTortoise: Boolean;
begin
  HasSel := SelectedRepoIndex >= 0;
  HasTortoise := FTortoiseProc <> '';
  FBtnRemove.Enabled := HasSel;
  FBtnOpen.Enabled := HasSel;
  FBtnCommit.Enabled := HasSel and HasTortoise;
  FBtnPush.Enabled := HasSel and HasTortoise;
end;

procedure TfrmMain.UpdateStatusBar;
var
  S: string;
begin
  if FConfig.Repos.Count = 0 then
    S := 'No repositories watched. Click "Add repository..." to start.'
  else
    S := Format('Last checked: %s   |   %d repositories   |   %s',
      [FormatDateTime('hh:nn:ss', Now), FConfig.Repos.Count, SummaryText]);
  if FPaused then
    S := S + '   |   PAUSED';
  FStatusBar.SimpleText := S;
end;

procedure TfrmMain.ShowBalloon(const ATitle, AHint: string;
  AFlag: TBalloonFlags);
begin
  TrayIcon.BalloonTitle := ATitle;
  TrayIcon.BalloonHint := AHint;
  TrayIcon.BalloonFlags := AFlag;
  TrayIcon.BalloonTimeout := 6000;
  TrayIcon.ShowBalloonHint;
end;

procedure TfrmMain.ApplyConfigChanges;
begin
  Timer.Interval := FConfig.PollInterval * 1000;
  SetAutoStart(FConfig.AutoStart, ParamStr(0));
  CheckRepos(False);
end;

procedure TfrmMain.ShowManager;
begin
  Show;
  if WindowState = wsMinimized then
    WindowState := wsNormal;
  BringToFront;
  SetForegroundWindow(Handle);
end;

procedure TfrmMain.AddRepository;
var
  Dlg: TSelectDirectoryDialog;
  Path: string;
begin
  Dlg := TSelectDirectoryDialog.Create(Self);
  try
    Dlg.Title := 'Select Git Repository Folder';
    Dlg.Options := [ofPathMustExist, ofFileMustExist, ofEnableSizing];
    if not Dlg.Execute then
      Exit;
    Path := NormalizeRepoPath(Dlg.FileName);
  finally
    Dlg.Free;
  end;

  if not IsGitRepoDir(Path) then
  begin
    Application.MessageBox(
      PChar('The selected folder is not a Git repository:' + LineEnding + Path),
      'gitob', MB_ICONWARNING or MB_OK);
    Exit;
  end;

  if not FConfig.AddRepo(Path) then
  begin
    Application.MessageBox('This repository is already in the watch list.',
      'gitob', MB_ICONINFORMATION or MB_OK);
    Exit;
  end;

  FConfig.Save;
  CheckRepos(False);
end;

procedure TfrmMain.RemoveRepository(AIndex: Integer);
var
  Path: string;
begin
  if (AIndex < 0) or (AIndex >= FConfig.Repos.Count) then
    Exit;
  Path := FConfig.Repos[AIndex];
  if Application.MessageBox(
    PChar('Remove this repository from the watch list?' + LineEnding +
      LineEnding + Path),
    'gitob', MB_ICONQUESTION or MB_YESNO) <> mrYes then
    Exit;
  FConfig.RemoveRepo(AIndex);
  FConfig.Save;
  CheckRepos(False);
end;

procedure TfrmMain.LaunchRepoCommand(AIndex: Integer; const ACommand: string);
var
  Err: string;
begin
  if (AIndex < 0) or (AIndex >= FConfig.Repos.Count) then
    Exit;
  if not LaunchTortoiseCommand(FTortoiseProc, FConfig.Repos[AIndex],
    ACommand, Err) then
  begin
    Application.MessageBox(PChar(Err), 'gitob', MB_ICONERROR or MB_OK);
    Exit;
  end;
  { TortoiseGit runs asynchronously; re-check soon after it launches }
  PostActionTimer.Enabled := False;
  PostActionTimer.Enabled := True;
end;

{ Runs "git push" synchronously in ARepoPath using the git.exe found at startup. }
function TfrmMain.PushRepo(AIndex: Integer; out AError: string): Boolean;
var
  Params: TStringArray;
  OutText: string;
  ExitCode: Integer;
begin
  Result := False;
  AError := '';
  if (AIndex < 0) or (AIndex >= FConfig.Repos.Count) then
  begin
    AError := 'Unknown repository.';
    Exit;
  end;
  if FGitExe = '' then
  begin
    AError := 'git.exe was not found.';
    Exit;
  end;

  Params := TStringArray.Create('-C', FConfig.Repos[AIndex], 'push');
  if not RunCapture(FGitExe, Params, 120000, OutText, ExitCode) then
  begin
    AError := 'Failed to start git.exe.';
    Exit;
  end;

  if ExitCode = 0 then
    Result := True
  else
  begin
    OutText := Trim(OutText);
    if OutText = '' then
      AError := Format('git push failed (exit code %d).', [ExitCode])
    else
      AError := Format('git push failed (exit code %d):' + LineEnding + '%s',
        [ExitCode, OutText]);
  end;
end;

procedure TfrmMain.PushAllRepos;
var
  I, Pushed, Failed, Skipped: Integer;
  Err: string;
  Report: string;

  procedure AddLine(const S: string);
  begin
    if Report <> '' then
      Report := Report + LineEnding;
    Report := Report + S;
  end;

begin
  if FConfig.Repos.Count = 0 then
    Exit;
  if FGitExe = '' then
  begin
    Application.MessageBox('git.exe was not found on this system.',
      'gitob', MB_ICONERROR or MB_OK);
    Exit;
  end;

  Screen.Cursor := crHourGlass;
  Pushed := 0;
  Failed := 0;
  Skipped := 0;
  Report := '';
  try
    for I := 0 to FConfig.Repos.Count - 1 do
    begin
      if not DirectoryExists(FConfig.Repos[I]) then
      begin
        Inc(Skipped);
        AddLine(ExtractFileName(ExcludeTrailingPathDelimiter(FConfig.Repos[I])) +
          ': skipped (folder not found)');
        Continue;
      end;
      if PushRepo(I, Err) then
      begin
        Inc(Pushed);
        AddLine(ExtractFileName(ExcludeTrailingPathDelimiter(FConfig.Repos[I])) +
          ': pushed');
      end
      else
      begin
        Inc(Failed);
        AddLine(ExtractFileName(ExcludeTrailingPathDelimiter(FConfig.Repos[I])) +
          ': FAILED' + LineEnding + '  ' + StringReplace(Err, LineEnding,
          LineEnding + '  ', [rfReplaceAll]));
      end;
    end;
  finally
    Screen.Cursor := crDefault;
  end;

  CheckRepos(False);

  Report := Format('%d pushed, %d failed, %d skipped', [Pushed, Failed, Skipped]) +
    LineEnding + LineEnding + Report;
  if Failed > 0 then
    Application.MessageBox(PChar(Report), 'Push all - completed with errors',
      MB_ICONWARNING or MB_OK)
  else
    Application.MessageBox(PChar(Report), 'Push all', MB_ICONINFORMATION or MB_OK);
end;

{ UI event handlers }

procedure TfrmMain.ListViewSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateButtons;
end;

procedure TfrmMain.ListViewMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Item: TListItem;
begin
  if Button = mbRight then
  begin
    Item := FListView.GetItemAt(X, Y);
    if Item <> nil then
    begin
      FListView.ItemIndex := Item.Index;
      Item.Selected := True;
      Item.Focused := True;
    end;
  end;
end;

procedure TfrmMain.ListViewDblClick(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := SelectedRepoIndex;
  if Idx >= 0 then
    OpenFolder(FConfig.Repos[Idx]);
end;

procedure TfrmMain.BtnAddClick(Sender: TObject);
begin
  AddRepository;
end;

procedure TfrmMain.BtnRemoveClick(Sender: TObject);
begin
  RemoveRepository(SelectedRepoIndex);
end;

procedure TfrmMain.BtnRefreshClick(Sender: TObject);
begin
  CheckRepos(False);
end;

procedure TfrmMain.BtnCommitClick(Sender: TObject);
begin
  LaunchRepoCommand(SelectedRepoIndex, 'commit');
end;

procedure TfrmMain.BtnPushClick(Sender: TObject);
begin
  LaunchRepoCommand(SelectedRepoIndex, 'push');
end;

procedure TfrmMain.BtnOpenClick(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := SelectedRepoIndex;
  if Idx >= 0 then
    OpenFolder(FConfig.Repos[Idx]);
end;

procedure TfrmMain.BtnSettingsClick(Sender: TObject);
begin
  MenuSettingsClick(Sender);
end;

procedure TfrmMain.TrayDblClick(Sender: TObject);
begin
  ShowManager;
end;

procedure TfrmMain.MenuAddClick(Sender: TObject);
begin
  AddRepository;
end;

procedure TfrmMain.MenuRefreshClick(Sender: TObject);
begin
  CheckRepos(False);
end;

procedure TfrmMain.MenuPushAllClick(Sender: TObject);
begin
  PushAllRepos;
end;

procedure TfrmMain.MenuPauseClick(Sender: TObject);
begin
  FPaused := not FPaused;
  UpdateStatusBar;
end;

procedure TfrmMain.MenuSettingsClick(Sender: TObject);
var
  Dlg: TfrmSettings;
begin
  Dlg := TfrmSettings.Create(Self);
  try
    Dlg.PollInterval := FConfig.PollInterval;
    Dlg.Notifications := not FConfig.Notifications;
    Dlg.AutoStart := FConfig.AutoStart;
    Dlg.IgnoreUntracked := FConfig.IgnoreUntracked;
    if Dlg.ShowModal = mrOk then
    begin
      FConfig.PollInterval := Dlg.PollInterval;
      FConfig.Notifications := not Dlg.Notifications;
      FConfig.AutoStart := Dlg.AutoStart;
      FConfig.IgnoreUntracked := Dlg.IgnoreUntracked;
      FConfig.Save;
      ApplyConfigChanges;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TfrmMain.MenuManagerClick(Sender: TObject);
begin
  ShowManager;
end;

procedure TfrmMain.MenuExitClick(Sender: TObject);
begin
  FFullyQuit := True;
  Close;
end;

procedure TfrmMain.MenuRepoCommitClick(Sender: TObject);
begin
  LaunchRepoCommand(TMenuItem(Sender).Tag, 'commit');
end;

procedure TfrmMain.MenuRepoPushClick(Sender: TObject);
begin
  LaunchRepoCommand(TMenuItem(Sender).Tag, 'push');
end;

procedure TfrmMain.MenuRepoPullClick(Sender: TObject);
begin
  LaunchRepoCommand(TMenuItem(Sender).Tag, 'pull');
end;

procedure TfrmMain.MenuRepoSyncClick(Sender: TObject);
begin
  LaunchRepoCommand(TMenuItem(Sender).Tag, 'sync');
end;

procedure TfrmMain.MenuRepoLogClick(Sender: TObject);
begin
  LaunchRepoCommand(TMenuItem(Sender).Tag, 'log');
end;

procedure TfrmMain.MenuRepoRevertClick(Sender: TObject);
begin
  LaunchRepoCommand(TMenuItem(Sender).Tag, 'revert');
end;

procedure TfrmMain.MenuRepoStatusClick(Sender: TObject);
begin
  LaunchRepoCommand(TMenuItem(Sender).Tag, 'repostatus');
end;

procedure TfrmMain.MenuRepoOpenClick(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := TMenuItem(Sender).Tag;
  if (Idx >= 0) and (Idx < FConfig.Repos.Count) then
    OpenFolder(FConfig.Repos[Idx]);
end;

procedure TfrmMain.MenuRepoRemoveClick(Sender: TObject);
begin
  RemoveRepository(TMenuItem(Sender).Tag);
end;

procedure TfrmMain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if not FFullyQuit then
  begin
    CanClose := False;
    Hide;
  end;
end;

end.
