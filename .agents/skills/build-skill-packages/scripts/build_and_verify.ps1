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

$MAX_NAME_LEN = 64
$MAX_DESC_LEN = 1024
$MAX_COMPAT_LEN = 500
$MAX_BODY_CHARS = 500000
$MAX_SKILL_MD_BYTES = 10 * 1024 * 1024
$MAX_PACKAGE_FILES = 100
$MAX_PACKAGE_DEPTH = 3
$MAX_PACKAGE_BYTES = 100 * 1024 * 1024

function Get-FrontmatterScalar {
  param(
    [string]$Frontmatter,
    [string]$Key
  )
  $lines = $Frontmatter -split "\r?\n"
  $keyPattern = '^' + [regex]::Escape($Key) + ':[ \t]*(.*)$'
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $m = [regex]::Match($lines[$i], $keyPattern)
    if (-not $m.Success) { continue }
    $rest = $m.Groups[1].Value.Trim()
    if ($rest -match '^[>|][-+]?$') {
      $blockLines = [System.Collections.Generic.List[string]]::new()
      for ($j = $i + 1; $j -lt $lines.Count; $j++) {
        $sub = $lines[$j]
        if ([string]::IsNullOrWhiteSpace($sub)) {
          $blockLines.Add('')
          continue
        }
        if ($sub -match '^[ \t]+') {
          $blockLines.Add($sub.Trim())
        } else {
          break
        }
      }
      $joiner = if ($rest.StartsWith('>')) { ' ' } else { "`n" }
      $nonEmpty = @($blockLines | Where-Object { $_ -ne '' })
      return ($nonEmpty -join $joiner).Trim()
    }
    if ((($rest.StartsWith('"')) -and ($rest.EndsWith('"'))) -or
        (($rest.StartsWith("'")) -and ($rest.EndsWith("'")))) {
      if ($rest.Length -ge 2) {
        $rest = $rest.Substring(1, $rest.Length - 2)
      }
    }
    return $rest
  }
  return $null
}

function Get-SkillDiskFiles {
  param([string]$SkillDir)
  $excludedNames = @('.DS_Store', 'Thumbs.db', 'desktop.ini')
  Get-ChildItem -Force -Recurse -File $SkillDir | Where-Object {
    if ($_.Name -in $excludedNames -or $_.Name.EndsWith('.pyc')) { return $false }
    $rel = $_.FullName.Substring($SkillDir.Length + 1).Replace('\', '/')
    if ($rel -match '(^|/)\.local(/|$)' -or $rel -match '(^|/)__MACOSX(/|$)') { return $false }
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

# 2. SKILL.md フロントマター・本文・参照ファイル検証
$skillNames = @('hitokoto', 'hitokoto-family')
foreach ($name in $skillNames) {
  $skillDir = Join-Path $repoRoot "skills\$name"
  $skillMd = Join-Path $skillDir 'SKILL.md'
  if (-not (Test-Path -LiteralPath $skillMd)) {
    Add-CheckResult -Check "フロントマター ($name)" -Passed $false -Detail 'SKILL.md が見つかりません'
    Add-CheckResult -Check "SKILL.md 本文 ($name)" -Passed $false -Detail 'SKILL.md が見つかりません'
    Add-CheckResult -Check "参照ファイル実在 ($name)" -Passed $false -Detail 'SKILL.md が見つかりません'
    continue
  }
  $rawBytes = [System.IO.File]::ReadAllBytes($skillMd)
  $raw = [System.Text.Encoding]::UTF8.GetString($rawBytes)
  $fmMatch = [regex]::Match($raw, '(?s)^---\r?\n(.*?)\r?\n---(?:\r?\n(.*))?$')
  if (-not $fmMatch.Success) {
    Add-CheckResult -Check "フロントマター ($name)" -Passed $false -Detail 'YAML フロントマターがありません'
    Add-CheckResult -Check "SKILL.md 本文 ($name)" -Passed $false -Detail 'YAML フロントマターがありません'
    Add-CheckResult -Check "参照ファイル実在 ($name)" -Passed $false -Detail 'YAML フロントマターがありません'
    continue
  }
  $fm = $fmMatch.Groups[1].Value
  $body = if ($fmMatch.Groups[2].Success) { $fmMatch.Groups[2].Value } else { '' }

  $nameVal = Get-FrontmatterScalar -Frontmatter $fm -Key 'name'
  if ($null -eq $nameVal) { $nameVal = '' }
  $nameFmtOk = $nameVal -cmatch '^[a-z0-9]+(-[a-z0-9]+)*$'
  $nameLenOk = ($nameVal.Length -ge 1) -and ($nameVal.Length -le $MAX_NAME_LEN)
  $nameMatchOk = ($nameVal -ceq $name)
  $nameOk = $nameFmtOk -and $nameLenOk -and $nameMatchOk

  $descVal = Get-FrontmatterScalar -Frontmatter $fm -Key 'description'
  $descLen = if ($null -ne $descVal) { $descVal.Trim().Length } else { 0 }
  $descOk = ($descLen -ge 1) -and ($descLen -le $MAX_DESC_LEN)

  $compatVal = Get-FrontmatterScalar -Frontmatter $fm -Key 'compatibility'
  $compatLen = if ($null -ne $compatVal) { $compatVal.Trim().Length } else { 0 }
  $compatOk = ($null -eq $compatVal) -or ($compatLen -le $MAX_COMPAT_LEN)

  $fmDetail = "name=$nameVal (一致=$nameMatchOk, 形式=$nameFmtOk, $($nameVal.Length)/${MAX_NAME_LEN}文字), description=${descLen}/${MAX_DESC_LEN}文字"
  if ($null -ne $compatVal) {
    $fmDetail += ", compatibility=${compatLen}/${MAX_COMPAT_LEN}文字"
  }
  Add-CheckResult -Check "フロントマター ($name)" -Passed ($nameOk -and $descOk -and $compatOk) -Detail $fmDetail

  $bodyNonEmpty = -not [string]::IsNullOrWhiteSpace($body)
  $bodyChars = $body.Length
  $trimmedBody = $body -replace "(\r?\n)+$", ''
  $bodyLines = if ([string]::IsNullOrEmpty($trimmedBody)) { 0 } else { ($trimmedBody -split "\r?\n").Count }
  $bodyCharsOk = ($bodyChars -le $MAX_BODY_CHARS)
  $fileBytes = $rawBytes.Length
  $fileBytesOk = ($fileBytes -lt $MAX_SKILL_MD_BYTES)
  Add-CheckResult -Check "SKILL.md 本文 ($name)" -Passed ($bodyNonEmpty -and $bodyCharsOk -and $fileBytesOk) -Detail "本文=${bodyChars}/${MAX_BODY_CHARS}文字, ${bodyLines}行 (非空=$bodyNonEmpty), サイズ=${fileBytes}バイト (<10MB)"

  $refMatches = [regex]::Matches($body, 'references/[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)*')
  $refPaths = @($refMatches | ForEach-Object { $_.Value } | Sort-Object -Unique)
  $missingRefs = @($refPaths | Where-Object {
    -not (Test-Path -LiteralPath (Join-Path $skillDir ($_ -replace '/', '\')))
  })
  $refsDetail = if ($missingRefs.Count -eq 0) {
    "参照 $($refPaths.Count) 件すべて実在"
  } else {
    "未検出: $($missingRefs -join ', ')"
  }
  Add-CheckResult -Check "参照ファイル実在 ($name)" -Passed ($missingRefs.Count -eq 0) -Detail $refsDetail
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
  $diskMap = @{}
  [long]$diskTotalBytes = 0
  $deepEntries = [System.Collections.Generic.List[string]]::new()
  foreach ($f in (Get-SkillDiskFiles -SkillDir $skillDir)) {
    $rel = $f.FullName.Substring($skillDir.Length + 1).Replace('\', '/')
    $key = "$name/$rel"
    $diskTotalBytes += $f.Length
    $diskMap[$key] = @{
      Length = $f.Length
      Hash   = (Get-FileHash -Algorithm SHA256 -LiteralPath $f.FullName).Hash
    }
    if ((($key -split '/').Count - 1) -gt $MAX_PACKAGE_DEPTH) {
      $deepEntries.Add($key)
    }
  }

  $hasRootSkillMd = $diskMap.ContainsKey("$name/SKILL.md")
  $fileCountOk = ($diskMap.Count -le $MAX_PACKAGE_FILES)
  $depthOk = ($deepEntries.Count -eq 0)
  $uncompressedOk = ($diskTotalBytes -lt $MAX_PACKAGE_BYTES)
  $pkgOk = $hasRootSkillMd -and $fileCountOk -and $depthOk -and $uncompressedOk
  Add-CheckResult -Check "パッケージ制限 ($name)" -Passed $pkgOk -Detail "ファイル数=$($diskMap.Count)/$MAX_PACKAGE_FILES, 非圧縮合計=${diskTotalBytes}バイト (<100MB), 深さ<=$MAX_PACKAGE_DEPTH ($depthOk), ルートSKILL.md=$hasRootSkillMd"

  if (-not (Test-Path -LiteralPath $zipPath)) {
    if ($CheckOnly) {
      Add-CheckResult -Check "ZIP 検証 ($name.zip)" -Passed $true -Detail '未生成（Git管理外・配布時は自動ビルド、ローカル生成はオプションなしで実行）'
    } else {
      Add-CheckResult -Check "ZIP 検証 ($name.zip)" -Passed $false -Detail 'ZIP ファイルが存在しません'
    }
    continue
  }

  $zipMap = @{}
  $badEntries = [System.Collections.Generic.List[string]]::new()
  $zip = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
  try {
    foreach ($entry in $zip.Entries) {
      $entryName = $entry.FullName
      if ($entryName.Contains('\') -or
          $entryName -match '(^|/)\.local(/|$)' -or
          $entryName -match '(^|/)__MACOSX(/|$)' -or
          $entryName.EndsWith('.pyc') -or
          $entryName -match '(^|/)(\.DS_Store|Thumbs\.db|desktop\.ini)$') {
        $badEntries.Add($entryName)
      }
      if ($entryName.EndsWith('/')) { continue }
      if ((($entryName -split '/').Count - 1) -gt $MAX_PACKAGE_DEPTH) {
        $badEntries.Add($entryName)
      }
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

  $zipFileBytes = (Get-Item -LiteralPath $zipPath).Length
  $zipSizeOk = ($zipFileBytes -lt $MAX_PACKAGE_BYTES)
  $diskKeys = ($diskMap.Keys | Sort-Object) -join '|'
  $zipKeys = ($zipMap.Keys | Sort-Object) -join '|'
  $keysMatch = ($diskKeys -eq $zipKeys)
  $mismatchedFiles = @($diskMap.Keys | Where-Object {
    (-not $zipMap.ContainsKey($_)) -or
    ($zipMap[$_].Length -ne $diskMap[$_].Length) -or
    ($zipMap[$_].Hash -ne $diskMap[$_].Hash)
  })
  $zipOk = ($badEntries.Count -eq 0) -and $keysMatch -and ($mismatchedFiles.Count -eq 0) -and $zipSizeOk
  $zipDetail = if ($zipOk) {
    "$($zipMap.Count) 件一致, ZIP=${zipFileBytes}バイト (<100MB, POSIX パス・不要ファイル混入なし)"
  } else {
    "bad=$($badEntries.Count), keysMatch=$keysMatch, zipSizeOk=$zipSizeOk, mismatch=$($mismatchedFiles -join ', ')"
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
foreach ($relHtml in @('index.html')) {
  $htmlPath = Join-Path $repoRoot $relHtml
  if (-not (Test-Path -LiteralPath $htmlPath)) { continue }
  $htmlDir = Split-Path $htmlPath -Parent
  $htmlText = [System.IO.File]::ReadAllText($htmlPath, [System.Text.UTF8Encoding]::new($false))
  foreach ($m in [regex]::Matches($htmlText, '(?:href|src)="([^"#]+)(?:#[^"]*)?"')) {
    $href = $m.Groups[1].Value
    if ($href -match '^(https?|mailto|javascript|data):') { continue }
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
  '.agents\skills\build-skill-packages\SKILL.md'
)) {
  $full = Join-Path $repoRoot $relPath
  if (Test-Path -LiteralPath $full) {
    $publicDocFiles.Add((Get-Item -LiteralPath $full))
  }
}
foreach ($dirName in @('skills', 'samples', '.agents\agents', '.agents\rules', '.agents\references')) {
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