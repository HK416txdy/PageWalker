# PageWalker 像素素材库

这里存放可复用的美术源素材。当前 Flutter 原型仍从 `app/assets/` 读取示例图片和故事。新增源素材要经过打包和注册才能在阅读器中显示。

| 目录 | 用途 |
| --- | --- |
| `common/` | 通用地形、河岸与水面、道路、植被、通用物件及地图标记 |
| `chinese/` | 中国古代主题 |
| `fantasy/` | 西方奇幻主题 |
| `modern/` | 现代都市主题 |
| `characters/` | 可叠加的角色身体、发型、服装与配饰 |

三个主题共用相同的目录结构。整栋建筑放在 `buildings/`，可拼装的屋顶、墙体、门、窗分别放在 `roofs/`、`walls/`、`doors/`、`windows/` 下。桥梁、室内陈设和其他主题物件分别放在 `bridges/`、`interiors/`、`props/`。

例如，松树可以在各主题中复用，放到 `common/vegetation/`。中式客栈的青瓦屋顶放到 `chinese/buildings/roofs/`。同一角色的各层使用相同的画布尺寸和脚底锚点，便于换装时对齐。

空目录中的 `.gitkeep` 只用于保留目录结构。
