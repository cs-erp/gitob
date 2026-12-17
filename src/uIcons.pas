unit uIcons;

{$mode objfpc}{$H+}

interface

uses
  Graphics, uGitStatus;

function StateColor(AState: TRepoState): TColor;
function StateName(AState: TRepoState): string;
function CreateAppIcon: TIcon;
function CreateTrayIcon(AState: TRepoState; const AAppIcon: TIcon): TIcon;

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

procedure FillCircle(C: TCanvas; ACX, ACY, ARadius: Integer);
begin
  C.Pen.Style := psClear;
  C.Brush.Style := bsSolid;
  C.Brush.Color := clWhite;
  C.Ellipse(ACX - ARadius, ACY - ARadius, ACX + ARadius + 1,
    ACY + ARadius + 1);
  C.Pen.Style := psSolid;
end;

function CreateAppIcon: TIcon;
var
  Bmp: TBitmap;
  C: TCanvas;
begin
  Result := TIcon.Create;
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(32, 32);
    C := Bmp.Canvas;

    { Neutral dark background so white accents can be tinted per state }
    C.Brush.Style := bsSolid;
    C.Brush.Color := RGBToColor(32, 36, 44);
    C.Pen.Color := RGBToColor(32, 36, 44);
    C.FillRect(0, 0, 32, 32);

    { White Git branch glyph }
    C.Pen.Color := clWhite;
    C.Pen.Width := 3;
    C.MoveTo(10, 10);
    C.LineTo(10, 22);
    C.MoveTo(10, 17);
    C.LineTo(21, 13);
    FillCircle(C, 10, 8, 3);
    FillCircle(C, 10, 24, 3);
    FillCircle(C, 21, 12, 3);

    Result.Assign(Bmp);
  finally
    Bmp.Free;
  end;
end;

procedure TintWhitePixels(Bmp: TBitmap; AColor: TColor);
var
  X, Y: Integer;
  Pix: TColor;
  R, G, B: Byte;
begin
  for Y := 0 to Bmp.Height - 1 do
    for X := 0 to Bmp.Width - 1 do
    begin
      Pix := Bmp.Canvas.Pixels[X, Y];
      R := Red(Pix);
      G := Green(Pix);
      B := Blue(Pix);
      if (R > 200) and (G > 200) and (B > 200) then
        Bmp.Canvas.Pixels[X, Y] := AColor;
    end;
end;

procedure DrawStateBadge(C: TCanvas; AState: TRepoState);
const
  CX = 24;
  CY = 24;
  R = 7;
var
  Glyph: string;
  Tw, Th: Integer;
begin
  C.Brush.Style := bsSolid;
  C.Brush.Color := StateColor(AState);
  C.Pen.Color := RGBToColor(32, 36, 44);
  C.Pen.Width := 1;
  C.Ellipse(CX - R, CY - R, CX + R + 1, CY + R + 1);

  C.Brush.Style := bsClear;
  C.Font.Name := 'Segoe UI';
  C.Font.Style := [fsBold];
  C.Font.Height := -13;
  C.Font.Color := clWhite;
  if AState = rsError then
    Glyph := '?'
  else
    Glyph := '!';
  Tw := C.TextWidth(Glyph);
  Th := C.TextHeight(Glyph);
  C.TextOut(CX - Tw div 2, CY - Th div 2, Glyph);
end;

function CreateTrayIcon(AState: TRepoState; const AAppIcon: TIcon): TIcon;
var
  Bmp: TBitmap;
begin
  Result := TIcon.Create;
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize(32, 32);
    Bmp.Canvas.Draw(0, 0, AAppIcon);

    if AState <> rsClean then
    begin
      { Recolor the icon's white accents with the state color }
      TintWhitePixels(Bmp, StateColor(AState));
      { Paint the alert badge on top of the application icon }
      DrawStateBadge(Bmp.Canvas, AState);
    end;

    Result.Assign(Bmp);
  finally
    Bmp.Free;
  end;
end;

end.
