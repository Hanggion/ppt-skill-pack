# ppt-skill-pack

> 一套「AI 自动选技能、自动串链、自动验收」的 PPT 技能包。
> **本仓库不含任何第三方代码**：只提供安装配方 + 自研的编排器，安装时从原作者仓库实时拉取。

## 为什么需要它

单装一个 PPT 技能，常见三个问题：

1. 不知道**该用哪个**（模板库？原生生成？动效？网页演示？）
2. 一个技能**做不全**（有版面没备注、有 pptx 没 pdf、静态不动）
3. 做出来**不好看**，而且没人替你验收

这个包解决的正是第 1、2 点里的"选择"和"串联"，以及第 3 点——它自带一个**量化质量闸门**。

## 装什么

| 技能 | 角色 | 许可 | 上游 |
| --- | --- | --- | --- |
| `ppt-router` | **编排器（本仓库原创）** | MIT | 本仓库 `router/` |
| `ppt-master` | 产片核心：原生可编辑 pptx、动画、美化旧稿、图片还原、旁白 | MIT | [hugohe3/ppt-master](https://github.com/hugohe3/ppt-master) |
| `ppt-effects` | 动效层：22 个 morph/转场配方 | MIT | [HY-hue113/ppt-effects](https://github.com/HY-hue113/ppt-effects) |
| `cli-anything-wps` | 数据/图表驱动，pptx + PDF 同出（COM） | MIT | [yb2460/harness-anything](https://github.com/yb2460/harness-anything) |
| `gorden-ppt-skill` | 中文模板库（22 套，只换文字） | 自定义（见上游） | [GordenSun/GordenPPTSkill](https://github.com/GordenSun/GordenPPTSkill) |
| `guizang-ppt-skill` | 网页演示（杂志风 / 瑞士风） | **AGPL-3.0** | [op7418/guizang-ppt-skill](https://github.com/op7418/guizang-ppt-skill) |
| `html-ppt` | 网页演示（模板最多） | MIT | [lewislulu/html-ppt-skill](https://github.com/lewislulu/html-ppt-skill) |
| `ppt-speech-writer` | 给已有 pptx 写演讲备注（渲染+OCR+视觉盘点后逐页写） | 未声明（上游无 LICENSE） | [AI272/speaker](https://github.com/AI272/speaker) |
| `cn-defence-script` | 答辩/汇报逐字稿（提词器写法） | MIT | **本仓库 `skills-local/`（原创）** |

## 安装

安装器自身需要三样东西（与技能无关）：**git**、**curl**、**python3**（解压 tar.gz 用）。

### Windows

```powershell
git clone https://github.com/<你的账号>/ppt-skill-pack.git
cd ppt-skill-pack
powershell -File pack.ps1 -Action install
```

已存在则跳过；全部重装加 `-Force`；只装某几个用 `-Only`（**多个值用逗号**）：

```powershell
powershell -File pack.ps1 -Action install -Only ppt-master,ppt-effects
```

### macOS / Linux

```bash
git clone https://github.com/<你的账号>/ppt-skill-pack.git
cd ppt-skill-pack
./pack.sh install
```

### 装到别的 agent

```powershell
powershell -File pack.ps1 -Action install -Target ~/.claude/skills
./pack.sh install --target ~/.cursor/skills
```

默认目标是 `~/.dsh/skills`（DeepSeek Harness）。

## 检查更新

```powershell
powershell -File pack.ps1 -Action check     # 只比对，不动文件
powershell -File pack.ps1 -Action update    # 有变化的才更新
```

上游更新会被检测到（比对最新 commit），更新前自动备份到 `.backup/`。

## 自带的质量闸门

`router/scripts/ppt_audit.py` 对产出的 `.pptx` 做量化体检：

```bash
python3 router/scripts/ppt_audit.py "某.pptx" --want-animation
```

检查 10 项：出界 / 空页 / 字号层级 / 字体数 / 颜色数 / 单页字数 / 文本溢出 / **有无动画** / 有无转场 / 图片像素。
输出得分与 `escalate.level`（L0 微调 → L1 加动效 → L2 视觉重排 → L3 结构重做 → L4 停下来问）。

`ppt-router/SKILL.md` 里写明了默认美学基线与自动升级阶梯——**不需要用户提醒**。

## 许可

- 本仓库**原创部分**（`router/`、`pack.ps1`、`pack.sh`、`manifest.json`、文档）：MIT，见 [LICENSE](LICENSE)。
- **第三方技能**：版权归各原作者，许可见 [NOTICE.md](NOTICE.md)。本仓库**不包含**它们的代码，
  安装脚本从上游仓库即时获取；尤其 `guizang-ppt-skill` 为 AGPL-3.0，请遵守其条款。

## 已知事项

- `ppt-effects` 上游 `SKILL.md` 缺 YAML frontmatter，装完需补一段（见 `patches/`），否则技能列表里看不到它。
- `cli-anything-wps` 默认用 WPS 的 COM ProgID；想在 PowerPoint 上跑，见 `patches/` 里的改法。
- `ppt-speech-writer` 上游（`AI272/speaker`）**没有 LICENSE 文件**：本仓库不收录其代码，只指向上游安装；
  商用或再分发前请先联系作者。
- `cn-defence-script` 全平台未找到上游，判定为原创，直接随仓库分发（MIT）。
