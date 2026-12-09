# pack.ps1 — ppt-skill-pack 安装 / 检查 / 更新
#
#   powershell -File pack.ps1                      # 列出清单
#   powershell -File pack.ps1 -Action check        # 查上游有没有更新
#   powershell -File pack.ps1 -Action install      # 装缺失的（已存在则跳过）
#   powershell -File pack.ps1 -Action install -Force   # 全部重装
#   powershell -File pack.ps1 -Action install -Only ppt-master ppt-effects
#   powershell -File pack.ps1 -Action update       # 只更新有变化的
#   目标目录默认 ~/.dsh/skills，可用 -Target 指定（如 ~/.claude/skills）

param(
  [ValidateSet('list', 'check', 'install', 'update')]
  [string]$Action = 'list',
  [string[]]$Only = @(),
  [string]$Target = '',
  [switch]$Force
)

$ErrorActionPreference = 'Stop'
$Only = @($Only | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })

$root = Split-Path -Parent $PSCommandPath
$mani = Get-Content (Join-Path $root 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if (-not $Target) {
  $Target = $mani.defaultTarget -replace '^~', $env:USERPROFILE
}
$Target = ($Target -replace '^~', $env:USERPROFILE) -replace '/', '\'
$statePath = Join-Path $root '.pack-state.json'
$state = if (Test-Path $statePath) { Get-Content $statePath -Raw -Encoding UTF8 | ConvertFrom-Json } else { [pscustomobject]@{} }
$backupRoot = Join-Path $root '.backup'

function LatestCommit($repo, $branch) {
  $u = "https://api.github.com/repos/$repo/commits?per_page=1&sha=$branch"
  $r = & curl.exe -sS --max-time 40 -H 'Accept: application/vnd.github+json' $u 2>$null | Out-String
  try { $j = $r | ConvertFrom-Json; if ($j -is [array] -and $j.Count -gt 0) { return $j[0].sha } } catch {}
  return $null
}

# ── list ───────────────────────────────────────────────
if ($Action -eq 'list') {
  $mani.skills | Select-Object name, role, license, @{n='上游';e={ if ($_.repo) { $_.repo } else { '（未确认/手工）' } }}, size_hint |
    Format-Table -AutoSize
  "`n本仓库自带：ppt-router（原创编排器 + 质量闸门）"
  "安装目标：$Target"
  return
}

# ── check ──────────────────────────────────────────────
if ($Action -eq 'check') {
  $rows = foreach ($s in $mani.skills) {
    if (-not $s.repo) { [pscustomobject]@{ 技能=$s.name; 状态='无上游'; 上游='-'; 本地= if (Test-Path (Join-Path $Target $s.name)) {'已装'} else {'未装'} }; continue }
    $sha = LatestCommit $s.repo $s.branch
    $inst = Test-Path (Join-Path $Target $s.name)
    $rec = $state.PSObject.Properties[$s.name]
    $synced = if ($rec) { $rec.Value.sha } else { $null }
    $st = if (-not $inst) { '未装' } elseif (-not $sha) { '查不到' } elseif ($synced -and $synced -ne $sha) { '有新提交' } elseif ($synced) { '已最新' } else { '未记录' }
    [pscustomobject]@{ 技能=$s.name; 状态=$st; 上游= if ($sha) { $sha.Substring(0,8) } else { '-' }; 本地=$synced; 提交= if ($sha) { $sha.Substring(0,8) } else { '-' } }
  }
  $rows | Format-Table 技能, 状态, 上游, 提交 -AutoSize
  return
}

# ── install / update ──────────────────────────────────
New-Item -ItemType Directory -Force -Path $Target, $backupRoot | Out-Null

# 1) 先装自带的（原创）：ppt-router、cn-defence-script 等
foreach ($b in $mani.bundled) {
  if ($Only.Count -and $Only -notcontains $b.name) { continue }
  $dstB = Join-Path $Target $b.name
  if ((Test-Path $dstB) -and -not $Force) { "· 跳过 $($b.name)（自带，已存在）"; continue }
  if (Test-Path $dstB) { Move-Item $dstB (Join-Path $backupRoot "$($b.name)-$(Get-Date -f yyyyMMdd_HHmmss)") }
  $srcB = Join-Path $root $b.path
  if (-not (Test-Path $srcB)) { "  ✘ 自带路径缺失：$($b.path)"; continue }
  Copy-Item $srcB $dstB -Recurse
  "✔ $($b.name)（自带）→ $dstB"
}

# 2) 再装清单里的
foreach ($s in $mani.skills) {
  if ($Only.Count -and $Only -notcontains $s.name) { continue }
  if (-not $s.repo) { "· 跳过 $($s.name)：上游未确认（手工安装）"; continue }

  $dst = Join-Path $Target $s.name
  $exists = Test-Path $dst
  if ($Action -eq 'install' -and $exists -and -not $Force) { "· 跳过 $($s.name)：已存在（-Force 重装）"; continue }

  $sha = LatestCommit $s.repo $s.branch
  $rec = $state.PSObject.Properties[$s.name]
  if ($Action -eq 'update' -and $rec -and $sha -and $rec.Value.sha -eq $sha -and $exists) {
    "· $($s.name)：已最新（$($sha.Substring(0,8))）"; continue
  }

  $ts = Get-Date -Format 'yyyyMMdd_HHmmss'
  $tmp = Join-Path $env:TEMP "pack-$($s.name)-$ts"
  $tgz = "$tmp.tar.gz"
  if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $tmp | Out-Null

  "→ $($s.name)：下载 $($s.repo)@$($s.branch)"
  & curl.exe -sSL --max-time 1200 -o $tgz "https://codeload.github.com/$($s.repo)/tar.gz/refs/heads/$($s.branch)" 2>$null
  if (-not (Test-Path $tgz) -or (Get-Item $tgz).Length -lt 1000) { "  ✘ 下载失败，跳过"; continue }

  & python3 -c "import tarfile,sys; tarfile.open(sys.argv[1],'r:gz').extractall(sys.argv[2], filter='data')" $tgz $tmp
  $top = Get-ChildItem $tmp -Directory | Select-Object -First 1
  $src = if ($s.subpath) { Join-Path $top.FullName $s.subpath } else { $top.FullName }
  if (-not (Test-Path $src)) { "  ✘ 找不到 subpath [$($s.subpath)]，跳过"; continue }

  # 安全闸门：上游 SKILL.md 的 name 必须一致
  $upSkill = Get-ChildItem $src -Recurse -File -Filter 'SKILL.md' -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($upSkill) {
    $fm = Get-Content $upSkill.FullName -Raw -Encoding UTF8
    $nm = [regex]::Match($fm, '(?m)^name:\s*[''"]?([^''"\r\n]+)[''"]?').Groups[1].Value.Trim()
    if ($nm -and $nm -ne $s.name) {
      "  ✘ 上游 name=[$nm] ≠ 目标 [$($s.name)]（可能是同名的不同版本；加 -Force 可强行）"
      if (-not $Force) { continue }
    }
  }

  if ($exists) {
    $bak = Join-Path $backupRoot "$($s.name)-$ts"
    Move-Item $dst $bak
    "  旧版备份 → .backup\$($s.name)-$ts"
  }
  Move-Item $src $dst
  $n = (Get-ChildItem $dst -Recurse -File).Count
  "  ✔ 已安装 $($s.name)（$n 个文件）→ $dst"
  if ($s.post_install) { "  ⚠ $($s.post_install)" }

  $newState = [ordered]@{}
  foreach ($p in $state.PSObject.Properties) { $newState[$p.Name] = $p.Value }
  $newState[$s.name] = @{ sha = $sha; at = (Get-Date).ToString('s') }
  $newState | ConvertTo-Json -Depth 4 | Set-Content $statePath -Encoding UTF8

  Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
  Remove-Item $tgz -Force -ErrorAction SilentlyContinue
}

"`n完成。技能目录：$Target"

# 提醒：-Only 里写了清单外的名字（常见原因：用空格分隔了多个值）
if ($Only.Count) {
  $known = @($mani.skills.name) + @($mani.bundled.name)
  $missing = $Only | Where-Object { $known -notcontains $_ }
  if ($missing) {
    "⚠ 以下名字不在清单里：$($missing -join ', ')"
    "-File 模式下多个值要用逗号：-Only ppt-router,ppt-master"
  }
}
