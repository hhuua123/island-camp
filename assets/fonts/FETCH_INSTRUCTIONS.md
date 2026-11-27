# 字体获取说明

本工程运行需要 `assets/fonts/NotoSansCJKsc-Regular.otf`（16.4MB，因体积大不纳入 git）。

## 获取（任选其一）

```
curl -L --fail -o assets/fonts/NotoSansCJKsc-Regular.otf \
  "https://github.com/notofonts/noto-cjk/raw/main/Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf"
```

- 官方仓库：https://github.com/notofonts/noto-cjk
- 许可证：OFL 1.1，随工程保留于同目录 `LICENSE.txt`
- 版本基线：2026-11-27 下载副本，SHA-256 可在官方仓库核对

## 没有该文件时

游戏会回退到系统字体（macOS：PingFang SC）并在日志输出警告，功能不受影响；
但按验收口径（中文以随工程字体显示），正式交付前应恢复该文件。

来源记录另见项目根 `ASSET_SOURCES.md`。
