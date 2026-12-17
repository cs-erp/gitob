unit uSettings;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Spin, Dialogs;

type
  TfrmSettings = class(TForm)
    LblInterval: TLabel;
    FSpinInterval: TSpinEdit;
    FChkNotifications: TCheckBox;
    FChkAutoStart: TCheckBox;
    FChkIgnoreUntracked: TCheckBox;
    FBtnOK: TButton;
    FBtnCancel: TButton;
  private
    function GetPollInterval: Integer;
    procedure SetPollInterval(AValue: Integer);
    function GetNotifications: Boolean;
    procedure SetNotifications(AValue: Boolean);
    function GetAutoStart: Boolean;
    procedure SetAutoStart(AValue: Boolean);
    function GetIgnoreUntracked: Boolean;
    procedure SetIgnoreUntracked(AValue: Boolean);
  public
    property PollInterval: Integer read GetPollInterval write SetPollInterval;
    property Notifications: Boolean read GetNotifications write SetNotifications;
    property AutoStart: Boolean read GetAutoStart write SetAutoStart;
    property IgnoreUntracked: Boolean read GetIgnoreUntracked
      write SetIgnoreUntracked;
  end;

implementation

{$R *.lfm}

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
