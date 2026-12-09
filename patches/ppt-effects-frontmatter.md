# 安装后需要的一部手工改动

## ppt-effects：补 YAML frontmatter

上游 `HY-hue113/ppt-effects` 的 `SKILL.md` **没有 YAML frontmatter**，导致安装后：
- 技能列表里看不到它
- agent 不会自动调用

在 `~/.dsh/skills/ppt-effects/SKILL.md` **文件最前面**插入下面这段（含两行 `---`）：

```markdown
---
name: ppt-effects
description: 给现有 .pptx 注入 PowerPoint 原生动效与转场（22 个配方：湖景斜切/玻璃碎片/哲学字动/扇形展开/三段上滚/加载指针/环形开场/纯矢量动画/金边弧线/暗红塔影/中式滑转/六边形旋转/模糊遮罩/图片轮播/枫叶飘动/扫光动画/纵横导航栏/摄像机转场/情景演绎/照片接力/词云开场/园林摄影集）。当用户要「加动画」「加转场」「做片头」「morph」「让 PPT 会动」时使用。
---

```

一行 PowerShell 完成：

```powershell
$f = "$env:USERPROFILE\.dsh\skills\ppt-effects\SKILL.md"
$t = [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8)
if (-not $t.StartsWith('---')) {
  $fm = "---`nname: ppt-effects`ndescription: 给现有 .pptx 注入 PowerPoint 原生动效与转场（22 个配方）。当用户要「加动画」「加转场」「做片头」时使用。`n---`n`n"
  [IO.File]::WriteAllText($f, $fm + $t, (New-Object Text.UTF8Encoding($false)))
}
```
