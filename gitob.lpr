program gitob;

{$mode objfpc}{$H+}

uses
  Interfaces,
  Forms,
  Windows,
  uMain;

var
  Mutex: THandle;

{$R *.res}

begin
  Mutex := CreateMutexW(nil, True, 'Local\gitob-single-instance');
  if (Mutex <> 0) and (GetLastError = ERROR_ALREADY_EXISTS) then
    Exit;

  Application.Title:='Git Observer';
  Application.Initialize;
  Application.ShowMainForm := False;
  Application.CreateForm(TfrmMain, frmMain);
  if (ParamStr(1) = '--show') or (ParamStr(1) = '/show') then
    frmMain.Show;
  Application.Run;
end.
