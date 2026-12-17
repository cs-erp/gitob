program test_system;

{$mode objfpc}{$H+}

uses
  SysUtils, uSystem;

var
  TortoiseProc, GitExe: string;
  Failed: Integer;
begin
  Failed := 0;
  TortoiseProc := FindTortoiseGitProc;
  GitExe := FindGitExe(TortoiseProc);
  WriteLn('TortoiseGitProc: ', TortoiseProc);
  WriteLn('GitExe: ', GitExe);
  if TortoiseProc = '' then
  begin
    WriteLn('FAIL: TortoiseGitProc not found');
    Inc(Failed);
  end
  else
    WriteLn('PASS: TortoiseGitProc found');
  if (GitExe = '') or not FileExists(GitExe) then
  begin
    WriteLn('FAIL: GitExe not found');
    Inc(Failed);
  end
  else
    WriteLn('PASS: GitExe found');

  WriteLn('IsGitRepoDir(current dir): ', IsGitRepoDir(GetCurrentDir));
  WriteLn('AutoStart currently enabled: ', GetAutoStart);
  if Failed > 0 then
    Halt(1);
end.
