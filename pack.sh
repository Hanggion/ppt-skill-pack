#!/usr/bin/env bash
# pack.sh — ppt-skill-pack 安装器（macOS / Linux）
#   ./pack.sh                    # 列出清单
#   ./pack.sh check              # 查上游更新
#   ./pack.sh install            # 装缺失的
#   ./pack.sh install --force    # 全部重装
#   ./pack.sh install --only ppt-master ppt-effects
#   ./pack.sh install --target ~/.claude/skills
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ACTION="${1:-list}"; shift || true
FORCE=0; ONLY=(); TARGET=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --force) FORCE=1; shift ;;
    --only) shift; while [[ $# -gt 0 && "$1" != --* ]]; do ONLY+=("$1"); shift; done ;;
    --target) TARGET="$2"; shift 2 ;;
    *) shift ;;
  esac
done

MANI="$ROOT/manifest.json"
TARGET="${TARGET:-$(python3 -c "import json;print(json.load(open('$MANI'))['defaultTarget'])" | sed "s|^~|$HOME|")}"
TARGET="${TARGET/#\~/$HOME}"
mkdir -p "$TARGET"

py() { python3 -c "$1"; }

if [[ "$ACTION" == "list" ]]; then
  py "
import json
m=json.load(open('$MANI'))
for s in m['skills']:
    print('%-24s %-16s %-28s %s' % (s['name'], s.get('role',''), (s.get('repo') or '（未确认/手工）'), s.get('license','')))
print('\n自带：ppt-router（原创编排器 + 质量闸门）')
print('安装目标：$TARGET')
"
  exit 0
fi

if [[ "$ACTION" == "check" ]]; then
  py "
import json,urllib.request
m=json.load(open('$MANI'))
import os
for s in m['skills']:
    if not s.get('repo'): print('%-24s 无上游' % s['name']); continue
    url='https://api.github.com/repos/%s/commits?per_page=1&sha=%s' % (s['repo'], s.get('branch','main'))
    try:
        sha=json.load(urllib.request.urlopen(url))[0]['sha'][:8]
    except Exception as e:
        sha='查不到'
    inst='已装' if os.path.isdir(os.path.join('$TARGET', s['name'])) else '未装'
    print('%-24s %-8s 上游=%s' % (s['name'], inst, sha))
"
  exit 0
fi

# 装自带的（原创）
BUNDLED=$(py "
import json
m=json.load(open('$MANI'))
for b in m.get('bundled',[]): print('\t'.join([b['name'], b['path']]))
")
while IFS=$'\t' read -r bname bpath; do
  [[ -z "$bname" ]] && continue
  if [[ ${#ONLY[@]} -gt 0 ]] && [[ ! " ${ONLY[*]} " =~ " $bname " ]]; then continue; fi
  if [[ -d "$TARGET/$bname" && $FORCE -eq 0 ]]; then echo "· 跳过 $bname（自带，已存在）"; continue; fi
  rm -rf "$TARGET/$bname"
  cp -R "$ROOT/$bpath" "$TARGET/$bname"
  echo "✔ $bname（自带）→ $TARGET/$bname"
done <<< "$BUNDLED"

# 装清单
ENTRIES=$(py "
import json
m=json.load(open('$MANI'))
for s in m['skills']:
    if not s.get('repo'): continue
    print('\t'.join([s['name'], s['repo'], s.get('branch','main'), s.get('subpath','')]))
")

while IFS=$'\t' read -r name repo branch subpath; do
  [[ -z "$name" ]] && continue
  if [[ ${#ONLY[@]} -gt 0 ]] && [[ ! " ${ONLY[*]} " =~ " $name " ]]; then continue; fi
  dst="$TARGET/$name"
  if [[ -d "$dst" && $FORCE -eq 0 ]]; then echo "· 跳过 $name（已存在）"; continue; fi

  tmp="$(mktemp -d)"
  echo "→ $name：下载 $repo@$branch"
  if ! curl -sSL --max-time 1200 -o "$tmp/src.tar.gz" "https://codeload.github.com/$repo/tar.gz/refs/heads/$branch"; then
    echo "  ✘ 下载失败"; rm -rf "$tmp"; continue
  fi
  python3 - "$tmp/src.tar.gz" "$tmp" <<'PY'
import sys,tarfile
tarfile.open(sys.argv[1],'r:gz').extractall(sys.argv[2], filter='data')
PY
  top="$(find "$tmp" -maxdepth 1 -type d ! -path "$tmp" | head -1)"
  src="$top${subpath:+/$subpath}"
  if [[ ! -d "$src" ]]; then echo "  ✘ 找不到 subpath [$subpath]"; rm -rf "$tmp"; continue; fi

  up_name="$(grep -m1 -E '^name:' "$src/SKILL.md" 2>/dev/null | sed -E 's/^name:[[:space:]]*"?([^"]+)"?/\1/' | tr -d '\r' || true)"
  if [[ -n "$up_name" && "$up_name" != "$name" && $FORCE -eq 0 ]]; then
    echo "  ✘ 上游 name=[$up_name] ≠ 目标 [$name]（加 --force 可强行）"; rm -rf "$tmp"; continue
  fi

  rm -rf "$dst"
  mv "$src" "$dst"
  echo "  ✔ 已安装 $name → $dst"
  rm -rf "$tmp"
done <<< "$ENTRIES"

echo
echo "完成。技能目录：$TARGET"
