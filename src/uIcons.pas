unit uIcons;

{$mode objfpc}{$H+}

interface

uses
  Graphics, uGitStatus;

function StateColor(AState: TRepoState): TColor;
function StateName(AState: TRepoState): string;
function CreateStateIcon(AState: TRepoState): TIcon;

implementation

uses
  Classes, SysUtils;

function StateColor(AState: TRepoState): TColor;
begin
  case AState of
    rsClean: Result := RGBToColor(46, 160, 67);
    rsDirty: Result := RGBToColor(219, 154, 4);
    rsUnpushed: Result := RGBToColor(218, 54, 51);
  else
    Result := RGBToColor(110, 118, 129);
  end;
end;

function StateName(AState: TRepoState): string;
begin
  case AState of
    rsClean: Result := 'Clean';
    rsDirty: Result := 'Uncommitted changes';
    rsUnpushed: Result := 'Unpushed commits';
  else
    Result := 'Error';
  end;
end;

function CreateStateIcon(AState: TRepoState): TIcon;
var
  Bmp: TBitmap;
  C: TCanvas;
  TxtW, TxtH: Integer;
begin
  Result := TIcon.Create;
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(32, 32);
    C := Bmp.Canvas;
    C.Brush.Style := bsSolid;
    C.Brush.Color := StateColor(AState);
    C.FillRect(0, 0, 32, 32);

    C.Pen.Color := clWhite;
    case AState of
      rsClean:
        begin
          C.Pen.Width := 4;
          C.MoveTo(6, 17);
          C.LineTo(13, 24);
          C.LineTo(26, 8);
        end;
      rsDirty, rsUnpushed:
        begin
          C.Brush.Color := clWhite;
          C.FillRect(13, 6, 19, 20);
          C.FillRect(13, 22, 19, 27);
        end;
      rsError:
        begin
          C.Brush.Style := bsClear;
          C.Font.Name := 'Segoe UI';
          C.Font.Style := [fsBold];
          C.Font.Height := -24;
          C.Font.Color := clWhite;
          TxtW := C.TextWidth('?');
          TxtH := C.TextHeight('?');
          C.TextOut((32 - TxtW) div 2, (32 - TxtH) div 2 - 1, '?');
        end;
    end;

    Result.Assign(Bmp);
  finally
    Bmp.Free;
  end;
end;

end.
