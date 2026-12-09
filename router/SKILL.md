---
name: ppt-router
description: PPT/演示任务的统一入口与编排器。当用户要做 PPT、答辩、汇报、美化旧稿、图片转 PPT、给 PPT 加讲稿/备注/旁白、或问"该用哪个 PPT 技能"时先加载本技能：它负责在 ppt-master / cli-anything-wps / gorden-ppt-skill / ppt-effects / guizang-ppt-skill / html-ppt / ppt-speech-writer 之间选路，并规定多技能的串联顺序与交接物。
---

# PPT 任务路由与编排

用户不可能记住每个技能的边界。**你的职责：选对人、串好链、只交付一个成品。**

> **产出必跑闸门**：任何 `.pptx` 生成后，立刻执行
> `python3 "<本技能目录>/scripts/ppt_audit.py" "<成品.pptx>" --want-animation`
> 按返回的 `escalate.level` 自动升级（见第八节）。**不要等用户说"不好看"。**

## 一、能力清单（一行一个，别再逐个读技能）

| 技能 | 能做什么 | **做不到** | 产出 |
| --- | --- | --- | --- |
| `ppt-master` | 原生可编辑形状；内置动画/转场；**美化旧稿**；**图片还原成 PPT**；填自己的模板；旁白音频；自播放 | 流程重（要走 routing 六条路线之一）；不给素材时容易空 | `.pptx`（原生）+ 可选旁白 |
| `cli-anything-wps` | **COM 驱动 PowerPoint/WPS**；JSON 数据驱动；matplotlib 图表；pptx 与 **PDF 同出**；4 套商务预设 | 模板少；版式偏卡片；需要元素不出画布 | `.pptx` + `.pdf` |
| `gorden-ppt-skill` | 22 套中文模板；**只换文字不破版**；出框/字号自检 | 无动画、无图表、版式固定 | `.pptx` |
| `ppt-effects` | 22 个 **morph/转场/片头**配方，注入现有 pptx | 版式固定；不是"从零做" | `.pptx` |
| `guizang-ppt-skill` / `html-ppt` / `slides` / `ljg-present` | 网页演示（HTML），视觉冲击强，可投屏/分享 | **不是 .pptx**，不能进 pptx 链 | `.html` |
| `ppt-speech-writer` | 读真实 .pptx → 逐页写**演讲备注**并写回 notes | 不做片 | `.pptx`（加备注）+ 讲稿 |
| `cn-defence-script`（**本包未附带**，本地有装则用） | 答辩/汇报**逐字稿**（口头稿） | 不做片 | `.md/.docx` |

## 二、四问定主链（按顺序问自己，不要问用户超过两个问题）

1. **交付物是 `.pptx` 吗？** 否 → 走网页链（`guizang` / `html-ppt`），结束。
2. **有现成 .pptx 要改吗？**
   - 要"美化/重排" → `ppt-master`（Beautify）
   - 只换文字、保留版式 → `gorden-ppt-skill`
   - 只要加动效/片头 → `ppt-effects`
3. **从零做，且要数据/图表 + PDF** → `cli-anything-wps`。
4. **从零做，要好看/可编辑/要动画/要旁白** → **`ppt-master`（默认）**。

仍不确定 → 选 `ppt-master`（上限最高），并在开场一句话说明理由。

## 三、预置流水线（只允许这些组合，最多 3 环）

| 场景 | 链 |
| --- | --- |
| 答辩/汇报，从零 | `ppt-master` 产片 → `ppt-speech-writer` 写备注（如需逐字稿且本机有 `cn-defence-script`，再追加一环） |
| 数据汇报 | `cli-anything-wps`（数据+图表+pptx/pdf） → 需要更精致时 `ppt-master`（Beautify） → 重导 PDF |
| 旧稿翻新 | `ppt-master`（Beautify）→ `ppt-speech-writer` 补备注 |
| 图片/截图成片 | `ppt-master`（Image→PPTX）→ 需要时 `ppt-effects` 加片头 |
| 模板党、赶时间 | `gorden-ppt-skill` → 需要动效再加 `ppt-effects` |
| 分享/发布会（网页） | `guizang-ppt-skill` 或 `html-ppt`，**不串 pptx 技能** |

**硬规则**
- 一条链里**只能有一个"产片器"**（ppt-master / cli-anything-wps / gorden / ppt-effects 四选一）。
- 后置**只允许三类**：加备注、出讲稿、转 PDF。
- 超过 3 环就停下，向用户说明并让他砍需求。

## 四、交接契约（不遵守就会丢工）

| 环节 | 交接物 | 要求 |
| --- | --- | --- |
| 素材 → 产片 | md / docx / pdf / 图片 / 一句话主题 | 先落盘再喂；不要凭记忆转述 |
| ppt-master 内部 | `deck-spec` → `svg_output/*.svg` → `.pptx` | **SVG→pptx 之后不要再改 SVG**，改了必须重跑 |
| 产片 → 加备注 | 成品 `.pptx` 绝对路径 | `ppt-speech-writer` 只读成品，不回改版式 |
| pptx → PDF | `.pptx` + COM 导出 | **PDF 永远是最后一步**（否则前面改动白导） |
| 交付 | 一个目录 | 命名 `主题-YYYYMMDD_HHMM.pptx`，同目录放 pdf/讲稿 |

## 五、开场必须先给 3 行计划

动手前先输出（不超过 5 行）：

```
主链：<技能A> → <技能B>（→ <技能C>）
理由：<一句话，对应用户哪句需求>
交付：<路径>（pptx / pdf / 讲稿）
```

用户没反对再执行。**不要闷头连跑四个技能再报告。**

## 六、反模式（出现就算失败）

- 把网页技能（`guizang`/`html-ppt`）塞进 pptx 链。
- 用 `gorden` 做完再让 `ppt-master` 美化（版式会被重排，白做）。
- 先导 PDF 再改 pptx。
- 同一环节换两个技能重做（比如 ppt-master 和 cli-anything-wps 各做一版让用户挑）——**除非用户明确要对比**。
- 素材没落盘就开始做片，中途靠对话记忆补内容。

## 七、成本提示

每多接一环，多一个会话轮次和相应 token。**能一环做完就别接第二环**；
`ppt-master` 单环成本最高（要读 workflow 文档），简单套模板的活交给 `gorden`。

## 八、质量闸门与自动升级（默认开启，不需要用户提醒）

### 默认美学基线（不问就按这个做）

| 项 | 默认值 |
| --- | --- |
| 画布 | 16:9（13.33×7.5 in） |
| 每页文字 | **≤ 240 字**（超过就拆页） |
| 字号层级 | 3–4 种（如 48/32/20/14），最小 ≥ 12pt |
| 字体 | ≤ 2 种（中英各一） |
| 颜色 | ≤ 8 种（主色 + 强调色 + 中性灰） |
| 动效 | **默认要有**：页间转场 + 关键页入场动画 |
| 风格来源 | `ppt-master` 的 brand/style 或 `cli-anything-wps` 的 `preset apply`，**不要裸排版** |

### 闸门（每次产出后必跑）

```
python3 "<ppt-router>/scripts/ppt_audit.py" "<成品.pptx>" --want-animation
```

输出里 `escalate.level` 决定下一步；**用户不需要知道这个命令存在**。

### 自动升级阶梯

| 级别 | 触发（audit 判定） | 动作 | 交接物 |
| --- | --- | --- | --- |
| **L0 微调** | 只有零散 warn | 就地把字号/配色/文字量改掉 | 同一个 pptx |
| **L1 动效** | 无 `p:timing`（且用户没要求静态） | `ppt-master` 的 `--animation*`，或 `ppt-effects` 注入转场/动画 | 同一 pptx |
| **L2 视觉重排** | warn ≥ 6（层级乱、配色杂、溢出多） | `ppt-master` **Beautify**（换主题/版式） | 新 pptx |
| **L3 结构重做** | 有 `fail`：出界 / 空页 / 形状 < 2 | 换骨架重做（`ppt-master` Generate，或换 `cli-anything-wps`） | 新 pptx |
| **L4 兜底** | L3 之后仍 fail | 停下来，把 audit 报告给用户，列出 2 个可选方案，让他选 | — |

**规则**
- 每次升级后**重跑 audit**，直到 `level ≤ 0` 或到达 L4。
- 单次任务**最多自动升级 2 次**（防死循环、防烧钱），第 3 次必须停下来问用户。
- 升级不算"接新环节"，不计入第三节的 3 环上限；但每次升级都要在最终汇报里写明。

### 什么时候**不**自动加动效

只有这三种情况可以静态交付（其余一律默认加）：
1. 用户明确说「静态」「不要动画」「打印用」「只要文字版」
2. 目标是 PDF 打印件（纸质评审）
3. 用户说「先看结构/先出草稿」

判断依据只取用户原话，不靠猜。

### 交付时必须附的三行

```
得分：<score>/100（fail <n> / warn <n>）
升级：<做过哪几级；没做的话写"已达标">
文件：<绝对路径>
```
