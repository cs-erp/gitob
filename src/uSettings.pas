unit uSettings;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Spin, Dialogs;

type
  TfrmSettings = class(TForm)
  private
    FSpinInterval: TSpinEdit;
    FChkNotifications: TCheckBox;
    FChkAutoStart: TCheckBox;
    FChkIgnoreUntracked: TCheckBox;
    FBtnOK: TButton;
    FBtnCancel: TButton;
    function GetPollInterval: Integer;
    procedure SetPollInterval(AValue: Integer);
    function GetNotifications: Boolean;
    procedure SetNotifications(AValue: Boolean);
    function GetAutoStart: Boolean;
    procedure SetAutoStart(AValue: Boolean);
    function GetIgnoreUntracked: Boolean;
    procedure SetIgnoreUntracked(AValue: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    property PollInterval: Integer read GetPollInterval write SetPollInterval;
    property Notifications: Boolean read GetNotifications write SetNotifications;
    property AutoStart: Boolean read GetAutoStart write SetAutoStart;
    property IgnoreUntracked: Boolean read GetIgnoreUntracked
      write SetIgnoreUntracked;
  end;

implementation

{ TfrmSettings }

constructor TfrmSettings.Create(AOwner: TComponent);
var
  Lbl: TLabel;
begin
  inherited CreateNew(AOwner);
  Caption := 'gitob Settings';
  BorderStyle := bsDialog;
  Position := poScreenCenter;
  ClientWidth := 360;
  ClientHeight := 228;
  Constraints.MinWidth := 360;
  Constraints.MinHeight := 228;

  Lbl := TLabel.Create(Self);
  Lbl.Parent := Self;
  Lbl.Caption := 'Poll interval (seconds):';
  Lbl.Left := 16;
  Lbl.Top := 22;
  Lbl.AutoSize := True;

  FSpinInterval := TSpinEdit.Create(Self);
  FSpinInterval.Parent := Self;
  FSpinInterval.Left := 210;
  FSpinInterval.Top := 18;
  FSpinInterval.Width := 90;
  FSpinInterval.MinValue := 5;
  FSpinInterval.MaxValue := 300;
  FSpinInterval.Value := 15;

  FChkNotifications := TCheckBox.Create(Self);
  FChkNotifications.Parent := Self;
  FChkNotifications.Caption := 'Show balloon notifications when a repo needs attention';
  FChkNotifications.Left := 16;
  FChkNotifications.Top := 62;
  FChkNotifications.Width := 330;
  FChkNotifications.Checked := True;

  FChkAutoStart := TCheckBox.Create(Self);
  FChkAutoStart.Parent := Self;
  FChkAutoStart.Caption := 'Start gitob with Windows';
  FChkAutoStart.Left := 16;
  FChkAutoStart.Top := 92;
  FChkAutoStart.Width := 330;
  FChkAutoStart.Checked := False;

  FChkIgnoreUntracked := TCheckBox.Create(Self);
  FChkIgnoreUntracked.Parent := Self;
  FChkIgnoreUntracked.Caption := 'Ignore untracked files (only staged/unstaged/conflicts)';
  FChkIgnoreUntracked.Left := 16;
  FChkIgnoreUntracked.Top := 122;
  FChkIgnoreUntracked.Width := 330;
  FChkIgnoreUntracked.Checked := False;

  FBtnOK := TButton.Create(Self);
  FBtnOK.Parent := Self;
  FBtnOK.Caption := 'OK';
  FBtnOK.Left := 166;
  FBtnOK.Top := 180;
  FBtnOK.Width := 80;
  FBtnOK.ModalResult := mrOk;
  FBtnOK.Default := True;

  FBtnCancel := TButton.Create(Self);
  FBtnCancel.Parent := Self;
  FBtnCancel.Caption := 'Cancel';
  FBtnCancel.Left := 258;
  FBtnCancel.Top := 180;
  FBtnCancel.Width := 80;
  FBtnCancel.ModalResult := mrCancel;
  FBtnCancel.Cancel := True;
end;

function TfrmSettings.GetPollInterval: Integer;
begin
  Result := FSpinInterval.Value;
end;

procedure TfrmSettings.SetPollInterval(AValue: Integer);
begin
  if AValue < FSpinInterval.MinValue then
    AValue := FSpinInterval.MinValue;
  if AValue > FSpinInterval.MaxValue then
    AValue := FSpinInterval.MaxValue;
  FSpinInterval.Value := AValue;
end;

function TfrmSettings.GetNotifications: Boolean;
begin
  Result := FChkNotifications.Checked;
end;

procedure TfrmSettings.SetNotifications(AValue: Boolean);
begin
  FChkNotifications.Checked := AValue;
end;

function TfrmSettings.GetAutoStart: Boolean;
begin
  Result := FChkAutoStart.Checked;
end;

procedure TfrmSettings.SetAutoStart(AValue: Boolean);
begin
  FChkAutoStart.Checked := AValue;
end;

function TfrmSettings.GetIgnoreUntracked: Boolean;
begin
  Result := FChkIgnoreUntracked.Checked;
end;

procedure TfrmSettings.SetIgnoreUntracked(AValue: Boolean);
begin
  FChkIgnoreUntracked.Checked := AValue;
end;

end.
