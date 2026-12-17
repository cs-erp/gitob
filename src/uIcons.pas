unit uIcons;

{$mode objfpc}{$H+}

interface

uses
  Graphics, ImgList, IntfGraphics, FPImage, LCLType,
  uGitStatus;

function StateColor(AState: TRepoState): TColor;
function StateName(AState: TRepoState): string;
procedure TintWhitePixels(Bmp: TBitmap; AColor: TColor);
procedure GetIcon(ImageList: TCustomImageList; Index: Integer; aIcon: TIcon; AColor: TColor);

implementation

uses
  Classes, SysUtils;

function StateColor(AState: TRepoState): TColor;
begin
  case AState of
    rsClean: Result := clWhite;
    rsDirty: Result := RGBToColor(240, 159, 159);
    rsUnpushed: Result := RGBToColor(175, 225, 171);
  else
    Result := RGBToColor(190, 138, 242);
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

procedure GetIcon(ImageList: TCustomImageList; Index: Integer; aIcon: TIcon; AColor: TColor);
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

      aIcon.Add(pf32bit, aResolution.Height, aResolution.Width);
      aIcon.Current := i;
      aIcon.Assign(TmpBmp);
    end;
  finally
    TmpBmp.Free;
  end;
end;

end.
