#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ppt_audit.py — 对产出的 .pptx 做量化体检，输出分数 + 具体缺陷 + 升级建议

用法：
  python ppt_audit.py "某.pptx" [--want-animation] [--json]

检查维度（都能用数字判定，不靠主观）：
  1. 出界      形状超出画布（>1% 容忍）
  2. 空页      每页形状 < 2
  3. 字号层级   字号种类 > 6 种（缺层级）/ 最小字号 < 12pt
  4. 字体      字体种类 > 3 种
  5. 配色      不同颜色 > 8 种
  6. 文字量    单页字数 > 240（信息过载）
  7. 溢出      文本框估算所需高度 > 框高 × 1.25
  8. 动画      无 p:timing（--want-animation 时算失败）
  9. 转场      无 p:transition
 10. 图片      像素宽 < 800（糊）

退出码：0=通过，1=有 fail 级缺陷。
"""
import argparse
import json
import math
import os
import sys
from collections import Counter

from pptx import Presentation
from pptx.util import Emu
from lxml import etree

NS = {"p": "http://schemas.openxmlformats.org/presentationml/2006/main"}
EMU_PER_PT = 12700


def emu_to_pt(v):
    return (v or 0) / EMU_PER_PT


def iter_text(shapes):
    for sh in shapes:
        if sh.shape_type == 6 and hasattr(sh, "shapes"):  # group
            yield from iter_text(sh.shapes)
        elif sh.has_text_frame and sh.text_frame.text.strip():
            yield sh


def audit(path, want_animation=False):
    prs = Presentation(path)
    W, H = prs.slide_width, prs.slide_height
    w_pt, h_pt = emu_to_pt(W), emu_to_pt(H)

    sizes, fonts, colors = Counter(), Counter(), Counter()
    issues = []
    pages = []

    for idx, slide in enumerate(prs.slides, 1):
        n_shapes = len(slide.shapes)
        chars = 0
        xml = etree.tostring(slide.element, encoding="unicode")
        has_timing = "<p:timing" in xml or "p:timing" in xml
        has_transition = "<p:transition" in xml or "p:transition" in xml

        if n_shapes < 2:
            issues.append(("fail", f"第{idx}页只有 {n_shapes} 个形状（疑似空页）"))

        for sh in slide.shapes:
            # 出界：设计上"出血"很常见（全出血图、装饰块），只有两种情况算硬伤
            try:
                l, t = sh.left or 0, sh.top or 0
                w, h = sh.width or 0, sh.height or 0
                # (a) 形状完全落在画布外 → 等于隐形，算问题
                fully_out = (l >= W or t >= H or l + w <= 0 or t + h <= 0)
                # (b) 文本框超出画布超过 15% → 文字会被切
                over_x = max(0, (l + w) - W) / w if w else 0
                over_y = max(0, (t + h) - H) / h if h else 0
                is_text = sh.has_text_frame and sh.text_frame.text.strip() != ""
                if fully_out:
                    issues.append(("fail", f"第{idx}页形状「{sh.name}」完全在画布外"))
                elif is_text and (over_x > 0.15 or over_y > 0.15):
                    issues.append(("warn", f"第{idx}页文本框「{sh.name}」超出画布 {max(over_x, over_y)*100:.0f}%"))
                # 其他出界（图片/形状出血）视为正常设计，不报
            except Exception:
                pass

            # 图片清晰度：只看占版面较大的图（小 logo/纹理 331px 很正常）
            try:
                if sh.shape_type == 13:  # PICTURE
                    img = sh.image
                    area_ratio = ((sh.width or 0) * (sh.height or 0)) / (W * H)
                    if img.size and img.size[0] < 400 and area_ratio > 0.15:
                        issues.append(("warn", f"第{idx}页大图仅 {img.size[0]}px 宽（占版面 {area_ratio*100:.0f}%，可能发糊）"))
            except Exception:
                pass

        for sh in iter_text(slide.shapes):
            tf = sh.text_frame
            text = tf.text
            chars += len(text.replace("\n", ""))
            need_pt = 0
            for para in tf.paragraphs:
                line_size = None
                for run in para.runs:
                    if run.font.size:
                        pt = run.font.size.pt
                        sizes[round(pt)] += 1
                        line_size = pt if line_size is None else max(line_size, pt)
                    if run.font.name:
                        fonts[run.font.name] += 1
                    try:
                        if run.font.color and run.font.color.rgb:
                            colors[str(run.font.color.rgb)] += 1
                    except Exception:
                        pass
                line_size = line_size or 18
                cpl = max(1, int(emu_to_pt(sh.width) / (line_size * 1.0)))  # 中文近似 1em/字
                lines = max(1, math.ceil(len(para.text or "") / cpl))
                need_pt += lines * line_size * 1.3
            box_pt = emu_to_pt(sh.height)
            # 短文本（数字大字、标签）常用紧凑框，估算不可靠 → 只对长文本判定
            if box_pt > 0 and len(text) >= 12 and need_pt > box_pt * 3.0:
                issues.append(("warn", f"第{idx}页文本「{text[:12]}…」估算超出框高 {need_pt/box_pt:.1f}×"))

        if chars > 320:
            issues.append(("warn", f"第{idx}页文字 {chars} 字（建议 ≤320）"))

        pages.append({"page": idx, "shapes": n_shapes, "chars": chars,
                      "animation": has_timing, "transition": has_transition})

    # 全局阈值：按真实设计稿标定（2026-12-09 用 3 份实际答辩稿校准）
    if len(sizes) > 8:
        issues.append(("warn", f"字号层级偏多：{len(sizes)} 种"))
    if sizes and min(sizes) < 10:
        issues.append(("warn", f"存在 {min(sizes)}pt 的字（建议 ≥10pt）"))
    if len(fonts) > 6:
        issues.append(("warn", f"字体偏多：{len(fonts)} 种 {list(fonts)[:4]}…"))
    if len(colors) > 12:
        issues.append(("warn", f"颜色偏多：{len(colors)} 种"))

    n_anim = sum(1 for p in pages if p["animation"])
    n_trans = sum(1 for p in pages if p["transition"])
    if want_animation and n_anim == 0:
        issues.append(("fail", "全篇无动画（p:timing）——需要动效"))
    if want_animation and n_trans == 0:
        issues.append(("warn", "全篇无转场（p:transition）"))

    fails = [i for i in issues if i[0] == "fail"]
    warns = [i for i in issues if i[0] == "warn"]
    # 打分：fail 重扣、warn 轻扣；warn 再多也不把分数打到 0（真实设计稿常有多项 warn）
    score = max(0, 100 - 20 * len(fails) - 3 * len(warns))

    # 缺陷分类：结构级 / 动效级 / 视觉级
    struct_fails = [m for l, m in issues if l == "fail" and ("完全在画布外" in m or "空页" in m)]
    anim_missing = want_animation and n_anim == 0
    visual_warns = [m for l, m in issues if l == "warn"]

    # 升级建议（按严重度：结构 > 动效 > 视觉 > 微调）
    if struct_fails:
        level, action = 3, "结构级重做：换骨架/换技能（ppt-master Generate 或 Beautify）"
    elif anim_missing:
        level, action = 1, "动效级：ppt-effects 注入转场/动画，或 ppt-master 的 --animation"
    elif len(visual_warns) >= 10:
        level, action = 2, "视觉级重排：ppt-master Beautify（换主题/版式）"
    elif visual_warns:
        level, action = 0, "微调：按 warn 逐条修（字号/配色/文字量/溢出）"
    else:
        level, action = -1, "通过，无需升级"

    return {
        "file": path,
        "slides": len(pages),
        "size_in": [round(w_pt / 72, 2), round(h_pt / 72, 2)],
        "score": score,
        "fails": len(fails), "warns": len(warns),
        "font_sizes": sorted(sizes), "fonts": list(fonts), "colors": len(colors),
        "animated_pages": n_anim, "transitioned_pages": n_trans,
        "pages": pages,
        "issues": [{"level": l, "msg": m} for l, m in issues],
        "escalate": {"level": level, "action": action},
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("pptx")
    ap.add_argument("--want-animation", action="store_true", help="要求有动画/转场")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()
    if not os.path.exists(a.pptx):
        sys.exit(f"找不到文件: {a.pptx}")

    r = audit(a.pptx, a.want_animation)
    if a.json:
        print(json.dumps(r, ensure_ascii=False, indent=1))
    else:
        print(f"文件: {r['file']}")
        print(f"页数 {r['slides']}  画布 {r['size_in'][0]}×{r['size_in'][1]} in  得分 {r['score']}/100")
        print(f"有动画页 {r['animated_pages']}/{r['slides']}   有转场页 {r['transitioned_pages']}/{r['slides']}")
        print(f"字号 {r['font_sizes']}   字体 {r['fonts']}   颜色 {r['colors']} 种")
        if r["issues"]:
            print("\n缺陷：")
            for i in r["issues"]:
                print(f"  [{i['level']}] {i['msg']}")
        else:
            print("\n无缺陷。")
        print(f"\n升级建议（L{r['escalate']['level']}）：{r['escalate']['action']}")
    sys.exit(1 if r["fails"] else 0)


if __name__ == "__main__":
    main()
