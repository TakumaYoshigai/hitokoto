param(
  [switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..\..'))
$results = [System.Collections.Generic.List[object]]::new()
$script:hasFailure = $false

function Add-CheckResult {
  param(
    [string]$Check,
    [bool]$Passed,
    [string]$Detail
  )
  if (-not $Passed) {
    $script:hasFailure = $true
  }
  $results.Add([PSCustomObject]@{
    Check  = $Check
    Status = if ($Passed) { 'PASS' } else { 'FAIL' }
    Detail = $Detail
  })
}

function Get-BytesSha256 {
  param([byte[]]$Bytes)
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    return ([BitConverter]::ToString($sha.ComputeHash($Bytes)) -replace '-', '')
  } finally {
    $sha.Dispose()
  }
}

function Get-StreamSha256 {
  param([System.IO.Stream]$Stream)
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    return ([BitConverter]::ToString($sha.ComputeHash($Stream)) -replace '-', '')
  } finally {
    $sha.Dispose()
  }
}

function Get-SkillDiskFiles {
  param([string]$SkillDir)
  $excludedNames = @('.DS_Store', 'Thumbs.db', 'desktop.ini')
  Get-ChildItem -Force -Recurse -File $SkillDir | Where-Object {
    if ($_.Name -in $excludedNames) { return $false }
    $rel = $_.FullName.Substring($SkillDir.Length + 1).Replace('\', '/')
    if ($rel -match '(^|/)\.local(/|$)') { return $false }
    return $true
  } | Sort-Object FullName
}

# 1. 2スキル間テンプレート同期チェック
$tpl1 = Join-Path $repoRoot 'skills\hitokoto\references\family_context_template.md'
$tpl2 = Join-Path $repoRoot 'skills\hitokoto-family\references\family_context_template.md'
if ((Test-Path -LiteralPath $tpl1) -and (Test-Path -LiteralPath $tpl2)) {
  $h1 = (Get-FileHash -Algorithm SHA256 -LiteralPath $tpl1).Hash
  $h2 = (Get-FileHash -Algorithm SHA256 -LiteralPath $tpl2).Hash
  Add-CheckResult -Check 'テンプレート同期' -Passed ($h1 -eq $h2) -Detail $(if ($h1 -eq $h2) { '両スキルの family_context_template.md が完全一致' } else { "SHA256不一致 ($h1 vs $h2)" })
} else {
  Add-CheckResult -Check 'テンプレート同期' -Passed $false -Detail 'テンプレートファイルが見つかりません'
}

# 2. SKILL.md フロントマター検証
$skillNames = @('hitokoto', 'hitokoto-family')
foreach ($name in $skillNames) {
  $skillMd = Join-Path $repoRoot "skills\$name\SKILL.md"
  if (-not (Test-Path -LiteralPath $skillMd)) {
    Add-CheckResult -Check "フロントマター ($name)" -Passed $false -Detail 'SKILL.md が見つかりません'
    continue
  }
  $raw = [System.IO.File]::ReadAllText($skillMd, [System.Text.UTF8Encoding]::new($false))
  $fmMatch = [regex]::Match($raw, '(?s)^---\r?\n(.*?)\r?\n---(?:\r?\n|$)')
  if (-not $fmMatch.Success) {
    Add-CheckResult -Check "フロントマター ($name)" -Passed $false -Detail 'YAML フロントマターがありません'
    continue
  }
  $fm = $fmMatch.Groups[1].Value
  $nameMatch = [regex]::Match($fm, '(?m)^name:\s*([^\r\n]+?)\s*$')
  $nameOk = $nameMatch.Success -and ($nameMatch.Groups[1].Value.Trim('"', "'") -eq $name)
  $descOk = ($fm -match '(?m)^description:\s*\S') -or ($fm -match '(?m)^description:\s*[>|][-+]?\r?\n\s+\S')
  $ok = $nameOk -and $descOk
  $detail = "name=$name ($nameOk), description=$descOk"
  Add-CheckResult -Check "フロントマター ($name)" -Passed $ok -Detail $detail
}

# 3. ビルド（-CheckOnly 未指定時）と ZIP エントリ・整合性検証
$distDir = Join-Path $repoRoot 'dist'
if (-not $CheckOnly) {
  [System.IO.Directory]::CreateDirectory($distDir) | Out-Null
  foreach ($name in $skillNames) {
    $skillDir = Join-Path $repoRoot "skills\$name"
    $zipPath = Join-Path $distDir "$name.zip"
    $tmpZipPath = Join-Path $distDir ".$name.zip.tmp"
    if (Test-Path -LiteralPath $tmpZipPath) {
      Remove-Item -LiteralPath $tmpZipPath -Force
    }
    $files = Get-SkillDiskFiles -SkillDir $skillDir
    $zip = [System.IO.Compression.ZipFile]::Open($tmpZipPath, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
      foreach ($f in $files) {
        $rel = $f.FullName.Substring($skillDir.Length + 1).Replace('\', '/')
        $entryName = "$name/$rel"
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
          $zip,
          $f.FullName,
          $entryName,
          [System.IO.Compression.CompressionLevel]::Optimal
        ) | Out-Null
      }
    } finally {
      $zip.Dispose()
    }
    Move-Item -LiteralPath $tmpZipPath -Destination $zipPath -Force
  }
}

foreach ($name in $skillNames) {
  $skillDir = Join-Path $repoRoot "skills\$name"
  $zipPath = Join-Path $distDir "$name.zip"
  if (-not (Test-Path -LiteralPath $zipPath)) {
    if ($CheckOnly) {
      Add-CheckResult -Check "ZIP 検証 ($name.zip)" -Passed $true -Detail '未生成（Git管理外・配布時は自動ビルド、ローカル生成はオプションなしで実行）'
    } else {
      Add-CheckResult -Check "ZIP 検証 ($name.zip)" -Passed $false -Detail 'ZIP ファイルが存在しません'
    }
    continue
  }
  $diskMap = @{}
  foreach ($f in (Get-SkillDiskFiles -SkillDir $skillDir)) {
    $rel = $f.FullName.Substring($skillDir.Length + 1).Replace('\', '/')
    $key = "$name/$rel"
    $diskMap[$key] = @{
      Length = $f.Length
      Hash   = (Get-FileHash -Algorithm SHA256 -LiteralPath $f.FullName).Hash
    }
  }

  $zipMap = @{}
  $badEntries = [System.Collections.Generic.List[string]]::new()
  $zip = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
  try {
    foreach ($entry in $zip.Entries) {
      $entryName = $entry.FullName
      if ($entryName.Contains('\') -or
          $entryName -match '(^|/)\.local(/|$)' -or
          $entryName -match '(^|/)(\.DS_Store|Thumbs\.db|desktop\.ini)$') {
        $badEntries.Add($entryName)
      }
      if ($entryName.EndsWith('/')) { continue }
      $stream = $entry.Open()
      try {
        $zipMap[$entryName] = @{
          Length = $entry.Length
          Hash   = (Get-StreamSha256 -Stream $stream)
        }
      } finally {
        $stream.Dispose()
      }
    }
  } finally {
    $zip.Dispose()
  }

  $diskKeys = ($diskMap.Keys | Sort-Object) -join '|'
  $zipKeys = ($zipMap.Keys | Sort-Object) -join '|'
  $keysMatch = ($diskKeys -eq $zipKeys)
  $mismatchedFiles = @($diskMap.Keys | Where-Object {
    (-not $zipMap.ContainsKey($_)) -or
    ($zipMap[$_].Length -ne $diskMap[$_].Length) -or
    ($zipMap[$_].Hash -ne $diskMap[$_].Hash)
  })
  $zipOk = ($badEntries.Count -eq 0) -and $keysMatch -and ($mismatchedFiles.Count -eq 0)
  $zipDetail = if ($zipOk) {
    "$($zipMap.Count) 件一致（POSIX パス・不要ファイル混入なし）"
  } else {
    "bad=$($badEntries.Count), keysMatch=$keysMatch, mismatch=$($mismatchedFiles -join ', ')"
  }
  Add-CheckResult -Check "ZIP 検証 ($name.zip)" -Passed $zipOk -Detail $zipDetail
}

# 4. 公開リンク切れ検証
$brokenLinks = [System.Collections.Generic.List[string]]::new()
$totalLinks = 0
foreach ($relMd in @('README.md', 'docs\gemini_skill_guide.md')) {
  $mdPath = Join-Path $repoRoot $relMd
  $mdDir = Split-Path $mdPath -Parent
  $mdText = [System.IO.File]::ReadAllText($mdPath, [System.Text.UTF8Encoding]::new($false))
  foreach ($m in [regex]::Matches($mdText, '\[[^\]]+\]\(([^)#\s]+)(?:#[^)]*)?\)')) {
    $href = $m.Groups[1].Value
    if ($href -match '^(https?|mailto|file):') { continue }
    $totalLinks++
    $target = [System.IO.Path]::GetFullPath((Join-Path $mdDir $href))
    if (-not (Test-Path -LiteralPath $target)) {
      $brokenLinks.Add("${relMd}: $href")
    }
  }
}
foreach ($relHtml in @('index.html', 'samples\index.html')) {
  $htmlPath = Join-Path $repoRoot $relHtml
  if (-not (Test-Path -LiteralPath $htmlPath)) { continue }
  $htmlDir = Split-Path $htmlPath -Parent
  $htmlText = [System.IO.File]::ReadAllText($htmlPath, [System.Text.UTF8Encoding]::new($false))
  foreach ($m in [regex]::Matches($htmlText, 'href="([^"#]+)(?:#[^"]*)?"')) {
    $href = $m.Groups[1].Value
    if ($href -match '^(https?|mailto|javascript):') { continue }
    $totalLinks++
    $target = [System.IO.Path]::GetFullPath((Join-Path $htmlDir $href))
    if (-not (Test-Path -LiteralPath $target)) {
      $brokenLinks.Add("$($relHtml.Replace('\', '/')): $href")
    }
  }
}
Add-CheckResult -Check '公開リンク検証' -Passed ($brokenLinks.Count -eq 0) -Detail $(if ($brokenLinks.Count -eq 0) { "計 $totalLinks 件の相対リンクが正常（切れ 0 件）" } else { "リンク切れ: $($brokenLinks -join '; ')" })

# 5. 非公開ファイル非リーク & AGENTS.md チェック
$privatePatterns = [System.Collections.Generic.List[string]]::new()
$localDir = Join-Path $repoRoot '.local'
if (Test-Path -LiteralPath $localDir) {
  foreach ($lf in (Get-ChildItem -Force -Recurse -File $localDir)) {
    foreach ($candidate in @($lf.Name, $lf.BaseName)) {
      if ($candidate.Length -ge 4) {
        $escaped = [regex]::Escape($candidate)
        if (-not $privatePatterns.Contains($escaped)) {
          $privatePatterns.Add($escaped)
        }
      }
    }
  }
}

$leakHits = [System.Collections.Generic.List[string]]::new()
$publicDocFiles = [System.Collections.Generic.List[System.IO.FileInfo]]::new()
foreach ($relPath in @(
  'README.md',
  'index.html',
  'LICENSE',
  'docs\gemini_skill_guide.md',
  'AGENTS.md',
  '.agents\rules\skill-authoring.md',
  '.agents\rules\sample-data.md',
  '.agents\skills\build-skill-packages\SKILL.md'
)) {
  $full = Join-Path $repoRoot $relPath
  if (Test-Path -LiteralPath $full) {
    $publicDocFiles.Add((Get-Item -LiteralPath $full))
  }
}
foreach ($dirName in @('skills', 'samples', '.agents\agents')) {
  $fullDir = Join-Path $repoRoot $dirName
  if (Test-Path -LiteralPath $fullDir) {
    foreach ($f in (Get-ChildItem -Recurse -File $fullDir)) {
      $publicDocFiles.Add($f)
    }
  }
}

$docPatternList = [System.Collections.Generic.List[string]]::new()
$docPatternList.Add('\.local')
foreach ($p in $privatePatterns) { $docPatternList.Add($p) }
$docRegex = $docPatternList -join '|'

foreach ($pf in $publicDocFiles) {
  $txt = [System.IO.File]::ReadAllText($pf.FullName, [System.Text.UTF8Encoding]::new($false))
  if ($txt -match $docRegex) {
    $leakHits.Add($pf.FullName.Substring($repoRoot.Length + 1).Replace('\', '/'))
  }
}

if ($privatePatterns.Count -gt 0) {
  $scriptRegex = $privatePatterns -join '|'
  foreach ($relPath in @('.gitignore', '.agents\skills\build-skill-packages\scripts\build_and_verify.ps1', '.agents\skills\build-skill-packages\scripts\build_and_verify.py')) {
    $full = Join-Path $repoRoot $relPath
    if (Test-Path -LiteralPath $full) {
      $txt = [System.IO.File]::ReadAllText($full, [System.Text.UTF8Encoding]::new($false))
      if ($txt -match $scriptRegex) {
        $leakHits.Add($relPath.Replace('\', '/'))
      }
    }
  }
}

Add-CheckResult -Check '非公開ファイル非リーク' -Passed ($leakHits.Count -eq 0) -Detail $(if ($leakHits.Count -eq 0) { '公開ファイル・スキル・サンプル・スクリプトに混入なし' } else { "検出: $($leakHits -join ', ')" })

$agentsPath = Join-Path $repoRoot 'AGENTS.md'
if (Test-Path -LiteralPath $agentsPath) {
  $agentsItem = Get-Item -LiteralPath $agentsPath
  $firstLine = (Get-Content -Encoding UTF8 -LiteralPath $agentsPath -TotalCount 1)
  $agentsOk = ($agentsItem.Length -lt 24000) -and ($firstLine -ne '---')
  Add-CheckResult -Check 'AGENTS.md 規約' -Passed $agentsOk -Detail "$($agentsItem.Length) バイト, フロントマターなし=$($firstLine -ne '---')"
} else {
  Add-CheckResult -Check 'AGENTS.md 規約' -Passed $false -Detail 'AGENTS.md が見つかりません'
}

$results | Format-Table -AutoSize | Out-String | Write-Output
if ($script:hasFailure) {
  Write-Output 'RESULT: FAIL'
  exit 1
} else {
  $modeLabel = if ($CheckOnly) { 'CheckOnly' } else { 'Build + Verify' }
  Write-Output "RESULT: PASS ($modeLabel)"
  exit 0
}