unit uIcons;

{$mode objfpc}{$H+}

interface

uses
  Graphics, ImgList, IntfGraphics, FPImage, LCLType,
  uGitStatus;

function StateImageIndex(AState: TRepoStates): TColor;
function StateColors(AState: TRepoState): TColor;
function StateColor(AState: TRepoStates): TColor;
function StateName(AState: TRepoStates): string;
procedure TintWhitePixels(Bmp: TBitmap; AColor: TColor);
procedure GetIcon(ImageList: TCustomImageList; Index: Integer; aIcon: TIcon;
  AColor: TColor; ADot: Boolean = False; ADotColor: TColor = clRed);
procedure DrawCornerDot(Bmp: TBitmap; AColor: TColor);

implementation

uses
  Classes, SysUtils;

function StateImageIndex(AState: TRepoStates): TColor;
begin
  if rsDirty in AState then
    Result := 1
  else if rsUnpushed in AState then
    Result := 2
  else if rsError in AState then
    Result := 3
  else
    Result := 0;
end;

function StateColors(AState: TRepoState): TColor;
begin
  if rsDirty = AState then
    Result := RGBToColor(240, 159, 159)
  else if rsUnpushed = AState then
    Result := RGBToColor(175, 225, 171)
  else if rsError = AState then
    Result := RGBToColor(190, 138, 242)
end;

function StateColor(AState: TRepoStates): TColor;
begin
  if rsDirty in AState then
    Result := RGBToColor(240, 159, 159)
  else if rsUnpushed in AState then
    Result := RGBToColor(175, 225, 171)
  else if rsError in AState then
    Result := RGBToColor(190, 138, 242)
  else
    Result := clWhite;
end;

function StateName(AState: TRepoStates): string;
begin
  if rsDirty in AState then
    Result := 'Uncommitted changes'
  else if rsUnpushed in AState then
    Result := 'Unpushed commits'
  else if rsError in AState then
    Result := 'Error'
  else
    Result := 'Clean';
end;

procedure TintWhitePixels(Bmp: TBitmap; AColor: TColor);
var
  IntfImg: TLazIntfImage;
  X, Y: Integer;
  C: TFPColor;
  TargetRGB: TColor;
  TR, TG, TB: Cardinal;
begin
  // Resolve system colors (like clWindowText) to raw RGB
  TargetRGB := ColorToRGB(AColor);
  TR := Red(TargetRGB);
  TG := Green(TargetRGB);
  TB := Blue(TargetRGB);

  IntfImg := Bmp.CreateIntfImage;
  try
    for Y := 0 to IntfImg.Height - 1 do
      for X := 0 to IntfImg.Width - 1 do
      begin
        C := IntfImg.Colors[X, Y];

        // Skip fully transparent pixels
        if C.alpha = 0 then
          Continue;

        // TFPColor channels are 16-bit (0..65535), TR/TG/TB are 8-bit (0..255).
        // Multiplying and dividing by 255 scales the pixel by AColor while
        // keeping full 16-bit precision and leaving C.alpha untouched.
        C.red   := (Cardinal(C.red)   * TR) div 255;
        C.green := (Cardinal(C.green) * TG) div 255;
        C.blue  := (Cardinal(C.blue)  * TB) div 255;

        IntfImg.Colors[X, Y] := C;
      end;

    Bmp.LoadFromIntfImage(IntfImg);
  finally
    IntfImg.Free;
  end;
end;

procedure DrawCornerDot(Bmp: TBitmap; AColor: TColor);
var
  IntfImg: TLazIntfImage;
  X, Y, W, H, D, CX, CY: Integer;
  C: TFPColor;
  TargetRGB: TColor;
  Radius2: Integer;
begin
  IntfImg := Bmp.CreateIntfImage;
  try
    W := IntfImg.Width;
    H := IntfImg.Height;
    if (W < 2) or (H < 2) then
      Exit;

    D := W div 2;
    if D < 2 then
      D := 2;

    TargetRGB := ColorToRGB(AColor);
    C.red   := Red(TargetRGB) * $101;
    C.green := Green(TargetRGB) * $101;
    C.blue  := Blue(TargetRGB) * $101;
    C.alpha := alphaOpaque;

    // Center of the dot, kept flush with the icon's bottom-right corner.
    CX := W - 1 - (D div 2);
    CY := H - 1 - (D div 2);
    Radius2 := (D * D) div 4;

    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
        if Sqr(X - CX) + Sqr(Y - CY) <= Radius2 then
          IntfImg.Colors[X, Y] := C;

    Bmp.LoadFromIntfImage(IntfImg);
  finally
    IntfImg.Free;
  end;
end;

procedure GetIcon(ImageList: TCustomImageList; Index: Integer; aIcon: TIcon;
  AColor: TColor; ADot: Boolean; ADotColor: TColor);
var
  i: Integer;
  aResolution: TCustomImageListResolution;
  TmpBmp: TBitmap;
begin
  TmpBmp := TBitmap.Create;
  try
    aIcon.Clear;
    for i := 0 to ImageList.ResolutionCount - 1 do
    begin
      aResolution := ImageList.ResolutionByIndex[i];
      aResolution.GetBitmap(Index, TmpBmp);

      TintWhitePixels(TmpBmp, AColor);
      if ADot then
        DrawCornerDot(TmpBmp, ADotColor);

      aIcon.Add(pf32bit, aResolution.Height, aResolution.Width);
      aIcon.Current := i;
      aIcon.Assign(TmpBmp);
    end;
  finally
    TmpBmp.Free;
  end;
end;

end.
