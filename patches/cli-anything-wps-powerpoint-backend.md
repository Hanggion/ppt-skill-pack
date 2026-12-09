# cli-anything-wps：把引擎从 WPS 换成 PowerPoint

上游（`yb2460/harness-anything`）的 `cli_anything/wps/utils/wps_backend.py` 里把 COM ProgID
写死成 WPS 的：

```python
PROGID_MAP = {
    "writer":  "KWPS.Application",
    "calc":    "KET.Application",
    "impress": "KWPP.Application",
}
```

而 MS Office 的 COM 与 VBA 兼容，改三行即可：

```python
MS_PROGID_MAP = {
    "writer":  "Word.Application",
    "calc":    "Excel.Application",
    "impress": "PowerPoint.Application",
}
```

推荐做法（本机采用，可回退）：**保留原表不动**，加一层后端选择：

```python
def _backend_name():
    return (os.environ.get("OFFICE_BACKEND") or "powerpoint").strip().lower()

def _progid_map():
    return PROGID_MAP if _backend_name() in ("wps", "kingsoft") else MS_PROGID_MAP
```

`find_wps()` 改成用 `_progid_map()` 取 ProgID，并加一层回退：
首个 ProgID Dispatch 失败时自动尝试另一个，把实际用到的写进 `OFFICE_BACKEND_USED`。

切换：

```powershell
$env:OFFICE_BACKEND = 'wps'      # 临时回 WPS
Remove-Item Env:\OFFICE_BACKEND  # 回到 PowerPoint（默认）
```

已验证（2026-12）：PowerPoint 连接成功，`SaveAs(pptx, 24)` + `SaveAs(pdf, 32)` 均正常；
WPS 分支（`KWPP.Application`）同样可连。

> 注意：`calc`（Excel）导出 PDF 用的是 `ExportAsFixedFormat`，常量与 Word 不同，
> 若只用 PPT 可忽略；若要批量转 xlsx→pdf，需单独验证。
