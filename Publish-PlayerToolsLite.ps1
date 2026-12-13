# Publish playertools-lite: the same build as NickB926/playertools, minus whitelisting.
# Run automatically at the end of Publish-PlayerTools.ps1 (after the main push), or by hand:
#   .\Publish-PlayerToolsLite.ps1
#
# What differs from the main repo:
#   * ships PlayerTools/_no_whitelist  -> the code turns every whitelist rule off
#     (features never pause for other players, no party kicks, no Whitelist box)
#   * whitelist.txt / whitelist.example.txt are not shipped
#   * the built-in whitelist UserIds are stripped from every file
#   * load string / update feed point at NickB926/playertools-lite
param(
  [string]$MainRoot = 'C:\Users\Revi\Documents\playertools',
  [string]$LiteRoot = 'C:\Users\Revi\Documents\playertools-lite',
  [switch]$DryRun # build the lite folder only: no clone, commit or push
)

$ErrorActionPreference = 'Stop'
$liteRepo = 'NickB926/playertools-lite'
$mainFeed = 'NickB926/playertools/main'
$liteFeed = 'NickB926/playertools-lite/main'
$utf8 = New-Object System.Text.UTF8Encoding $false
$gitIdentity = @('-c', 'user.email=nickb926@users.noreply.github.com', '-c', 'user.name=NickB926')

function Write-Utf8NoBom([string]$Path, [string]$Text) { [System.IO.File]::WriteAllText($Path, $Text, $utf8) }
function Invoke-Git {
  param([Parameter(ValueFromRemainingArguments = $true)][string[]]$GitArgs)
  & git @gitIdentity @GitArgs
  if ($LASTEXITCODE -ne 0) { throw "git $($GitArgs -join ' ') failed (exit $LASTEXITCODE)" }
}

$mainPt = Join-Path $MainRoot 'PlayerTools'
if (-not (Test-Path (Join-Path $mainPt 'version.json'))) { throw "Main build missing: $mainPt" }

# 1. Lite checkout (clone if the repo exists on GitHub, else a fresh folder).
$isNewRepo = $false
if ($DryRun) {
  New-Item -ItemType Directory -Force -Path $LiteRoot | Out-Null
} elseif (-not (Test-Path (Join-Path $LiteRoot '.git'))) {
  # "Not found" is an expected answer here; don't let PowerShell treat its stderr as fatal.
  $ErrorActionPreference = 'Continue'
  & gh repo view $liteRepo --json name 2>$null | Out-Null
  $exists = $LASTEXITCODE -eq 0
  $ErrorActionPreference = 'Stop'
  if ($exists) {
    & gh repo clone $liteRepo $LiteRoot
    if ($LASTEXITCODE -ne 0) { throw "gh repo clone $liteRepo failed" }
  } else {
    New-Item -ItemType Directory -Force -Path $LiteRoot | Out-Null
    Push-Location $LiteRoot
    try { git init -q; git branch -M main } finally { Pop-Location }
    $isNewRepo = $true
  }
} else {
  Push-Location $LiteRoot
  $ErrorActionPreference = 'Continue'
  try { git pull -q --ff-only 2>$null | Out-Null } finally { Pop-Location; $ErrorActionPreference = 'Stop' }
}

# 2. Whitelist UserIds to strip: the built-in tables of the main build.
$ids = New-Object System.Collections.Generic.HashSet[string]
foreach ($src in @(
    @{ File = 'PlayerTools_Obsidian.lua'; Table = 'OWN_ALT_USERIDS' },
    @{ File = 'AutoBetween.lua'; Table = 'BUILTIN_WHITELIST' })) {
  $path = Join-Path $mainPt $src.File
  if (-not (Test-Path $path)) { continue }
  $text = [System.IO.File]::ReadAllText($path)
  $m = [regex]::Match($text, "$($src.Table)\s*=\s*\{(.*?)\n\s*\}", 'Singleline')
  if ($m.Success) {
    foreach ($idm in [regex]::Matches($m.Groups[1].Value, '\[\s*(\d{5,})\s*\]')) { [void]$ids.Add($idm.Groups[1].Value) }
  }
}
if ($ids.Count -eq 0) { throw 'Found no built-in whitelist UserIds to strip - refusing to publish lite (table names changed?)' }
$idAlt = ($ids | ForEach-Object { [regex]::Escape($_) }) -join '|'
# A whole "[id] = true, -- name" line, then any inline "[id] = true," left (e.g. one-line tables).
$lineRe = [regex]"(?m)^[ \t]*(?:--[ \t]*)?\[[ \t]*'?(?:$idAlt)'?[ \t]*\][ \t]*=[ \t]*true,?[ \t]*(?:--[^\r\n]*)?\r?\n"
$inlineRe = [regex]"\[[ \t]*'?(?:$idAlt)'?[ \t]*\][ \t]*=[ \t]*true,?[ \t]*"

# 3. Copy the main build, minus whitelist files.
$litePt = Join-Path $LiteRoot 'PlayerTools'
if (Test-Path $litePt) { Remove-Item -Recurse -Force $litePt }
New-Item -ItemType Directory -Force -Path $litePt | Out-Null
$skip = @('whitelist.txt', 'whitelist.example.txt')
Get-ChildItem -LiteralPath $mainPt -File | Where-Object { $skip -notcontains $_.Name } | ForEach-Object {
  Copy-Item -Force $_.FullName (Join-Path $litePt $_.Name)
}
foreach ($rootFile in @('bootstrap.lua', 'Ataraxia.lua')) {
  $p = Join-Path $MainRoot $rootFile
  if (Test-Path $p) { Copy-Item -Force $p (Join-Path $LiteRoot $rootFile) }
}
Write-Utf8NoBom (Join-Path $litePt '_no_whitelist') "lite build: whitelist off`n"

# 4. Rewrite feed URLs and strip the UserIds in every code file.
$stripped = 0
$codeFiles = @(Get-ChildItem -LiteralPath $litePt -File | Where-Object { $_.Extension -in '.lua', '.iy' })
$codeFiles += Get-ChildItem -LiteralPath $LiteRoot -File -Filter *.lua
foreach ($f in $codeFiles) {
  $text = [System.IO.File]::ReadAllText($f.FullName)
  $new = $text.Replace($mainFeed, $liteFeed)
  $before = $new.Length
  $new = $lineRe.Replace($new, '')
  $new = $inlineRe.Replace($new, '')
  if ($new.Length -ne $before) { $stripped++ }
  if ($new -ne $text) { Write-Utf8NoBom $f.FullName $new }
}
# Safety net: no whitelist id may survive in a table entry.
foreach ($f in $codeFiles) {
  if ($inlineRe.IsMatch([System.IO.File]::ReadAllText($f.FullName))) { throw "Whitelist UserId left in $($f.Name)" }
}

# 5. version.json: same version/message as main, lite file list.
$ver = Get-Content (Join-Path $mainPt 'version.json') -Raw | ConvertFrom-Json
$files = @($ver.files | Where-Object { $_ -notmatch '/whitelist(\.example)?\.txt$' -and $_ -ne 'PlayerTools/version.json' })
$files += 'PlayerTools/_no_whitelist'
$files += 'PlayerTools/version.json'
$ver.files = $files
$verJson = ($ver | ConvertTo-Json -Depth 5) + [Environment]::NewLine
Write-Utf8NoBom (Join-Path $LiteRoot 'version.json') $verJson
Write-Utf8NoBom (Join-Path $litePt 'version.json') $verJson

$loadString = "loadstring(game:HttpGet(`"https://raw.githubusercontent.com/$liteFeed/bootstrap.lua`"))()"
Write-Utf8NoBom (Join-Path $LiteRoot 'README.md') @"
# PlayerTools Lite

Same as PlayerTools, without whitelisting: features never pause when other players
are in the server, nobody is kicked from your party, and there is no whitelist.

``````lua
$loadString
``````

Updates: Settings -> GitHub updates -> Check / Apply.
"@

if ($DryRun) {
  Write-Host "==> Lite dry run built in $LiteRoot ($($ids.Count) whitelist ids stripped from $stripped files) - nothing pushed"
  return
}

# 6. Commit and push.
Push-Location $LiteRoot
try {
  Invoke-Git add -A
  if (-not (git status --porcelain)) {
    Write-Host '==> Lite: no changes - nothing to push.'
    return
  }
  Invoke-Git commit -q -m "PlayerTools Lite $($ver.version): $($ver.message)"
  if ($isNewRepo) {
    & gh repo create $liteRepo --public --source=. --remote=origin --push
    if ($LASTEXITCODE -ne 0) { throw "gh repo create $liteRepo failed" }
  } else {
    Invoke-Git push -u origin HEAD
  }
} finally { Pop-Location }

Write-Host "==> Published PlayerTools Lite $($ver.version) ($($ids.Count) whitelist ids stripped from $stripped files)"
Write-Host "Lite load string:"
Write-Host $loadString
