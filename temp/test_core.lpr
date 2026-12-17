program test_core;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils,
  uGitStatus, uConfig;

var
  Passed, Failed: Integer;
  FixturesDir: string;
  GitExePath: string;

procedure Check(ACond: Boolean; const AName: string);
begin
  if ACond then
  begin
    Inc(Passed);
    WriteLn('PASS: ', AName);
  end
  else
  begin
    Inc(Failed);
    WriteLn('FAIL: ', AName);
  end;
end;

function Git(const ARepo: string; const AArgs: array of string;
  out AOutput: string): Boolean;
var
  Params: TStringArray;
  I, ExitCode: Integer;
begin
  SetLength(Params, Length(AArgs) + 2);
  Params[0] := '-C';
  Params[1] := ARepo;
  for I := 0 to High(AArgs) do
    Params[I + 2] := AArgs[I];
  Result := RunCapture(GitExePath, Params, 10000, AOutput, ExitCode) and
    (ExitCode = 0);
end;

procedure MustGit(const ARepo: string; const AArgs: array of string);
var
  OutText: string;
begin
  if not Git(ARepo, AArgs, OutText) then
    raise Exception.Create('git failed: ' + OutText);
end;

procedure WriteFileText(const AFileName, AContent: string);
var
  F: TFileStream;
  S: string;
begin
  ForceDirectories(ExtractFilePath(AFileName));
  F := TFileStream.Create(AFileName, fmCreate);
  try
    S := AContent;
    if Length(S) > 0 then
      F.WriteBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
end;

procedure DeleteTree(const ADir: string);
var
  OutText: string;
  ExitCode: Integer;
begin
  if DirectoryExists(ADir) then
    RunCapture(GetEnvironmentVariable('ComSpec'), ['/c', 'rmdir', '/s', '/q',
      ADir], 10000, OutText, ExitCode);
end;

procedure TestParser;
var
  S: TRepoStatus;
begin
  S := InitRepoStatus('C:\repos\demo');
  ParsePorcelainV2(
    '# branch.oid 1234567890abcdef' + #10 +
    '# branch.head main' + #10 +
    '# branch.upstream origin/main' + #10 +
    '# branch.ab +0 -0' + #10,
    S);
  Check(S.State = rsClean, 'parser: clean repo with upstream');
  Check(S.Branch = 'main', 'parser: branch name');
  Check(S.HasUpstream and (not S.NoUpstream), 'parser: upstream detected');
  Check(RepoStatusText(S) = 'Clean', 'parser: clean status text');

  S := InitRepoStatus('C:\repos\demo');
  ParsePorcelainV2(
    '# branch.oid 1234567890abcdef' + #10 +
    '# branch.head main' + #10 +
    '# branch.upstream origin/main' + #10 +
    '# branch.ab +3 -1' + #10 +
    '1 M. N... 100644 100644 100644 aaa bbb staged.txt' + #10 +
    '1 .M N... 100644 100644 100644 aaa bbb unstaged.txt' + #10 +
    '? untracked.txt' + #10 +
    'u UU N... 100644 100644 100644 100644 aaa bbb ccc conflict.txt' + #10,
    S);
  Check(S.State = rsUnpushed, 'parser: unpushed wins over dirty');
  Check(S.Ahead = 3, 'parser: ahead count');
  Check(S.Behind = 1, 'parser: behind count');
  Check((S.Staged = 1) and (S.Unstaged = 1) and (S.Untracked = 1) and
    (S.Conflicted = 1), 'parser: change counters');
  Check(Pos('3 unpushed', RepoStatusText(S)) = 1, 'parser: unpushed status text');
  Check(Pos('1 staged', RepoStatusText(S)) > 0, 'parser: staged in status text');

  S := InitRepoStatus('C:\repos\demo');
  ParsePorcelainV2(
    '# branch.oid 1234567890abcdef' + #10 +
    '# branch.head feature' + #10 +
    '1 .M N... 100644 100644 100644 aaa bbb file.txt' + #10,
    S);
  Check(S.NoUpstream and (S.State = rsUnpushed), 'parser: no upstream = unpushed');
  Check(RepoStatusText(S) = 'No upstream + 1 unstaged',
    'parser: no-upstream status text');

  S := InitRepoStatus('C:\repos\demo');
  ParsePorcelainV2(
    '# branch.oid 1234567890abcdef' + #10 +
    '# branch.head main' + #10 +
    '# branch.upstream origin/main' + #10 +
    '# branch.ab +0 -0' + #10 +
    '1 .M N... 100644 100644 100644 aaa bbb file.txt' + #10 +
    '? new.txt' + #10,
    S);
  Check(S.State = rsDirty, 'parser: dirty state');
  Check(RepoStatusText(S) = '2 changes: 1 unstaged, 1 untracked',
    'parser: dirty status text');

  S := InitRepoStatus('C:\repos\demo');
  ParsePorcelainV2(
    '# branch.oid (initial)' + #10 +
    '# branch.head main' + #10,
    S);
  Check((S.State = rsClean) and S.Initial and (not S.NoUpstream),
    'parser: initial empty repo is clean');

  S := InitRepoStatus('C:\repos\demo');
  ParsePorcelainV2(
    '# branch.oid 1234567890abcdef' + #10 +
    '# branch.head (detached)' + #10,
    S);
  Check(S.Detached and (not S.NoUpstream) and (S.State = rsClean),
    'parser: detached head');
  Check(RepoBranchText(S) = '(detached)', 'parser: detached branch text');
end;

procedure TestConfig;
var
  Cfg: TAppConfig;
  CfgFile: string;
begin
  CfgFile := IncludeTrailingPathDelimiter(FixturesDir) + 'test_config.ini';
  if FileExists(CfgFile) then
    DeleteFile(CfgFile);

  Cfg := TAppConfig.Create(CfgFile);
  try
    Cfg.Load;
    Check(Cfg.PollInterval = 15, 'config: default poll interval');
    Check(Cfg.Notifications and (not Cfg.AutoStart) and
      (not Cfg.IgnoreUntracked), 'config: default booleans');
    Check(Cfg.AddRepo('D:\repos\one\'), 'config: add repo');
    Check(not Cfg.AddRepo('d:\REPOS\one'), 'config: duplicate rejected (case-insensitive)');
    Check(Cfg.AddRepo('D:\repos\two'), 'config: add second repo');
    Check(Cfg.Repos.Count = 2, 'config: repo count');
    Cfg.PollInterval := 30;
    Cfg.Notifications := False;
    Cfg.AutoStart := True;
    Cfg.IgnoreUntracked := True;
    Cfg.Save;
  finally
    Cfg.Free;
  end;

  Cfg := TAppConfig.Create(CfgFile);
  try
    Cfg.Load;
    Check(Cfg.PollInterval = 30, 'config: poll interval round-trip');
    Check((not Cfg.Notifications) and Cfg.AutoStart and Cfg.IgnoreUntracked,
      'config: booleans round-trip');
    Check((Cfg.Repos.Count = 2) and (Cfg.Repos[0] = 'D:\repos\one') and
      (Cfg.Repos[1] = 'D:\repos\two'), 'config: repos round-trip');
    Cfg.RemoveRepo(0);
    Cfg.Save;
  finally
    Cfg.Free;
  end;

  Cfg := TAppConfig.Create(CfgFile);
  try
    Cfg.Load;
    Check((Cfg.Repos.Count = 1) and (Cfg.Repos[0] = 'D:\repos\two'),
      'config: removal persisted');
  finally
    Cfg.Free;
  end;

  Cfg := TAppConfig.Create(CfgFile);
  try
    Cfg.PollInterval := 1;
    { Load clamps only on read; verify read clamp via direct file }
    Cfg.Save;
  finally
    Cfg.Free;
  end;
end;

procedure TestIntegration;
var
  GitExe, Repo, Bare, Empty, NonRepo, Missing: string;
  S: TRepoStatus;
begin
  GitExe := GitExePath;
  Repo := IncludeTrailingPathDelimiter(FixturesDir) + 'repo_main';
  Bare := IncludeTrailingPathDelimiter(FixturesDir) + 'remote.git';
  Empty := IncludeTrailingPathDelimiter(FixturesDir) + 'repo_empty';
  NonRepo := IncludeTrailingPathDelimiter(FixturesDir) + 'broken_repo';
  Missing := IncludeTrailingPathDelimiter(FixturesDir) + 'does_not_exist';

  DeleteTree(Repo);
  DeleteTree(Bare);
  DeleteTree(Empty);
  DeleteTree(NonRepo);
  DeleteTree(NonRepo);
  ForceDirectories(NonRepo);
  WriteFileText(NonRepo + '\.git', 'gitdir: ' +
    IncludeTrailingPathDelimiter(FixturesDir) + 'no_such_gitdir' + #10);

  MustGit(FixturesDir, ['init', '--bare', Bare]);
  MustGit(FixturesDir, ['init', '-b', 'main', Repo]);
  MustGit(Repo, ['config', 'user.name', 'Test']);
  MustGit(Repo, ['config', 'user.email', 'test@example.com']);
  MustGit(Repo, ['remote', 'add', 'origin', Bare]);

  WriteFileText(Repo + '\a.txt', 'hello' + #10);
  MustGit(Repo, ['add', 'a.txt']);
  MustGit(Repo, ['commit', '-m', 'first']);
  MustGit(Repo, ['push', '-u', 'origin', 'main']);

  S := EvaluateRepo(GitExe, Repo, False);
  Check(S.State = rsClean, 'git: pushed clean repo');
  Check(S.Branch = 'main', 'git: branch main');

  WriteFileText(Repo + '\a.txt', 'changed' + #10);
  S := EvaluateRepo(GitExe, Repo, False);
  Check((S.State = rsDirty) and (S.Unstaged = 1), 'git: unstaged modification');

  MustGit(Repo, ['add', 'a.txt']);
  S := EvaluateRepo(GitExe, Repo, False);
  Check((S.State = rsDirty) and (S.Staged = 1), 'git: staged modification');

  WriteFileText(Repo + '\untracked.txt', 'new' + #10);
  S := EvaluateRepo(GitExe, Repo, False);
  Check((S.State = rsDirty) and (S.Untracked = 1) and (S.Staged = 1),
    'git: staged + untracked');
  S := EvaluateRepo(GitExe, Repo, True);
  Check((S.State = rsDirty) and (S.Untracked = 0),
    'git: ignore untracked option');

  MustGit(Repo, ['add', 'untracked.txt']);
  MustGit(Repo, ['commit', '-m', 'second']);
  S := EvaluateRepo(GitExe, Repo, False);
  Check((S.State = rsUnpushed) and (S.Ahead = 1),
    'git: local commit unpushed');

  MustGit(Repo, ['push']);
  S := EvaluateRepo(GitExe, Repo, False);
  Check(S.State = rsClean, 'git: clean after push');

  MustGit(FixturesDir, ['init', '-b', 'main', Empty]);
  S := EvaluateRepo(GitExe, Empty, False);
  Check((S.State = rsClean) and S.Initial, 'git: empty repo is clean');

  WriteFileText(Empty + '\file.txt', 'x' + #10);
  S := EvaluateRepo(GitExe, Empty, False);
  Check(S.State = rsDirty, 'git: empty repo with untracked file is dirty');

  S := EvaluateRepo(GitExe, NonRepo, False);
  Check((S.State = rsError) and (S.ErrorMsg = 'Not a Git repository'),
    'git: non-repo error');

  S := EvaluateRepo(GitExe, Missing, False);
  Check((S.State = rsError) and (S.ErrorMsg = 'Path not found'),
    'git: missing path error');

  S := EvaluateRepo('', Repo, False);
  Check((S.State = rsError) and (S.ErrorMsg = 'git.exe not found'),
    'git: missing git binary error');

  { no upstream scenario }
  DeleteTree(IncludeTrailingPathDelimiter(FixturesDir) + 'repo_noup');
  MustGit(FixturesDir, ['init', '-b', 'main',
    IncludeTrailingPathDelimiter(FixturesDir) + 'repo_noup']);
  Repo := IncludeTrailingPathDelimiter(FixturesDir) + 'repo_noup';
  MustGit(Repo, ['config', 'user.name', 'Test']);
  MustGit(Repo, ['config', 'user.email', 'test@example.com']);
  WriteFileText(Repo + '\b.txt', 'b' + #10);
  MustGit(Repo, ['add', 'b.txt']);
  MustGit(Repo, ['commit', '-m', 'first']);
  S := EvaluateRepo(GitExe, Repo, False);
  Check((S.State = rsUnpushed) and S.NoUpstream,
    'git: committed branch without upstream is unpushed');

  { overall state priority }
  Check(OverallState([]) = rsClean, 'overall: empty is clean');
end;

begin
  Passed := 0;
  Failed := 0;
  GitExePath := FileSearch('git.exe', GetEnvironmentVariable('PATH'));
  if GitExePath = '' then
  begin
    WriteLn('git.exe not found in PATH');
    Halt(2);
  end;
  FixturesDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) +
    'fixtures';
  ForceDirectories(FixturesDir);

  TestParser;
  TestConfig;
  TestIntegration;

  WriteLn;
  WriteLn(Format('Passed: %d, Failed: %d', [Passed, Failed]));
  if Failed > 0 then
    Halt(1);
end.
