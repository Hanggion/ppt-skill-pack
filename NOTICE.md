NOTICE — 第三方来源与许可
=========================

本仓库（ppt-skill-pack）**不包含**下列项目的源代码。安装脚本（pack.ps1 / pack.sh）
在运行时从各自上游仓库下载，因此代码的著作权与许可归各原作者所有。

1. ppt-master
   - 上游：https://github.com/hugohe3/ppt-master
   - 许可：MIT（Copyright (c) 2025-2026 Hugo He）
   - 用法：安装脚本只取 `skills/ppt-master/` 子目录

2. ppt-effects
   - 上游：https://github.com/HY-hue113/ppt-effects
   - 许可：MIT（Copyright (c) 2026 ppt-effects）

3. cli-anything-wps（harness-anything 的 WPS 分支）
   - 上游：https://github.com/yb2460/harness-anything
   - 许可：MIT
   - 备注：命令行需另行 `pip install -e .` 安装；本仓库不改动其许可声明

4. gorden-ppt-skill
   - 上游：https://github.com/GordenSun/GordenPPTSkill
   - 许可：仓库声明为 NOASSERTION（自定义许可），使用前请阅读上游 LICENSE

5. guizang-ppt-skill
   - 上游：https://github.com/op7418/guizang-ppt-skill
   - 许可：**AGPL-3.0**
   - 备注：AGPL 是强 copyleft 许可。本仓库只提供指向上游的安装配方，不分发其代码；
     若你在自己的项目里再分发该技能，需自行遵守 AGPL 条款

6. html-ppt
   - 上游：https://github.com/lewislulu/html-ppt-skill
   - 许可：MIT

7. ppt-speech-writer / cn-defence-script
   - 上游：未确认（GitHub 无同名仓库）
   - 处理：安装脚本跳过，需手工拷贝；本仓库不收录其内容

本仓库原创部分
---------------
- `router/`（ppt-router 编排技能 + ppt_audit.py 质量闸门）
- `pack.ps1` / `pack.sh` / `manifest.json` / 文档

许可：MIT，见 LICENSE。

致谢
----
感谢以上所有作者把技能开源。若你是某个上游的作者并希望调整此处署名或许可说明，
请提 issue，会在下一次提交中更正。
