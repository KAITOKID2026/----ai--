# 本地 AI 一键部署 · Local AI Oneclick for Windows

> **One-click local AI stack for Windows** — Docker + Ollama + Open WebUI + SearXNG + terminal + WeChat plugin.  
> No built-in API keys, all data on D: drive.
>
> 双击一个 `.bat`，在自己的 Windows 电脑上跑起一套完整的本地 AI 助手。  
> 不用命令行，不用敲代码，十几秒检查完，缺什么勾什么。

![平台](https://img.shields.io/badge/平台-Windows%2010%20%7C%2011-0078D6)
![内存](https://img.shields.io/badge/内存-16GB%2B-important)
![磁盘](https://img.shields.io/badge/磁盘-50GB%2B-yellow)
![Node](https://img.shields.io/badge/Node.js-LTS-339933)
![版本](https://img.shields.io/badge/版本-2026--12--01-blue)

---

## 这是什么

一套装在**你自己电脑上**的本地 AI 环境。双击运行，它会自动检查、自动配置，
把 Docker 容器、本地大模型、聊天界面、搜索、终端、微信插件全部串起来。

- 不内置任何 API Key，想接 DeepSeek 自己填，不想接就用本地 Ollama
- 大文件全放 D 盘（没有 D 盘退 E 盘），不往 C 盘塞几十 GB
- 密钥只写在本机 `%USERPROFILE%\.openclaw\openclaw.json`，不上传任何地方

---

## 一分钟上手

1. 双击 **`本地AI部署.bat`**，弹「是否允许更改」点 **是**
2. 等十几秒，左侧自动检查完成：
   - 🟢 绿点 = 已有
   - 🟡 黄点 = 还缺
3. 缺什么勾什么，填上自己的 DeepSeek Key，点 **开始部署**

| 情况 | 怎么勾 |
| --- | --- |
| 第一次装 | 勾「下载缺失模型」+「拉取缺失镜像」 |
| 以前装过 | 什么都不勾，直接点「开始部署」 |

---

## 关于 API Key

工具**不内置 Key**，需要你自己申请，否则只能用本地模型（慢一点，但免费）。

**申请步骤：**

1. 打开 <https://platform.deepseek.com>
2. 注册 / 登录 → 左侧 **API keys** → 创建 API key
3. 复制那串 `sk-...`，填到界面右下角的 **DeepSeek Key** 输入框

> 💡 新账号一般有赠送额度，个人用够撑一阵。
> 💡 **留空也能装** —— 不接 DeepSeek，聊天走本地 Ollama。
> 💡 已经有 Key 的机器，这里留空**不会覆盖**原来的。

---

## 数据都在 D 盘

工具会自己建好这些目录，不往 C 盘塞大文件：

| 目录 | 放什么 |
| --- | --- |
| `D:\AI\models` | 模型文件，几十 GB |
| `D:\AI\workplace` | AI 的工作目录，聊天和它写的文件 |
| `D:\AI\ai-oneclick` | 容器配置和密钥 |
| `D:\AI\logs` | 运行日志 |

> 没有 D 盘会退到 E 盘，再没有才用 C 盘，并在日志里提醒。

---

## 界面怎么看

**左边**是一列检查结果，每行前面一个圆点：

- 🟢 **绿点**：已经有了，不用管
- 🟡 **黄点**：还缺着，右边会写缺什么

**右边**是运行日志：

- 🟢 绿字：正常完成
- 🟡 黄字：提醒，通常是缺东西但被跳过了
- 🔴 红字：出错，看这一行就知道原因

**右下角**四个勾选框（默认全不勾）：

| 勾选框 | 什么时候勾 |
| --- | --- |
| 下载缺失模型 | 少模型才勾，会下几 GB 到 D 盘 |
| 拉取缺失镜像 | 少镜像才勾；不勾就不会启动容器，也不会偷偷下载 |
| 安装微信插件 | 想在微信里用它才勾 |
| 覆盖已有配置 | 想恢复默认设置才勾 |

---

## 装之前确认

- [ ] Windows 10 / 11，64 位
- [ ] 内存 **16GB 以上**
- [ ] D 盘至少留 **50GB**
- [ ] 有 NVIDIA 显卡就先装好驱动（没有也能用，只是慢）
- [ ] 电脑里有 **Node.js**，没有就去 <https://nodejs.org> 下 LTS 版
- [ ] 装的时候**别让电脑休眠**

---

## 装好之后

| 服务 | 地址 |
| --- | --- |
| AI 聊天 | <http://localhost:3000> |
| 搜索 | <http://localhost:8080> |
| 终端 | <http://localhost:8000/docs> |

打开聊天页面随便问一句，能回话就是装好了。

---

## 出问题先看这两步

1. 看右边日志里**红色那一行**，那就是原因
2. 点右下角「日志目录」，把日志发出来

**三种最常见：**

| 现象 | 解决 |
| --- | --- |
| Docker 没启动 | 开始菜单打开 Docker Desktop，等它变绿，再点「开始部署」 |
| 提示缺少模型或镜像 | 勾上对应的框，再点一次「开始部署」 |
| 窗口一闪就没了 | 右键 `本地AI部署.bat` → **以管理员身份运行** |

---

## ⚠️ 三个千万别做

1. **别**把压缩包里的文件单独拖出来，要整个文件夹一起用
2. **别**同时开两个窗口一起装
3. 下载时**别**关窗口

---

## 它都装了什么

| 组件 | 作用 |
| --- | --- |
| Docker Desktop | 容器底座 |
| Ollama | 本地大模型引擎，开机静默自启 |
| Open WebUI | 聊天界面 |
| SearXNG | 搜索 |
| OpenTerminal | 网页终端 |
| OpenClaw | AI 助手本体，装在电脑上，不在容器里 |
| 微信插件 | 让你在微信里也能找到它 |

---

## 卸载

先删容器（加 `-v` 会连聊天记录一起删）：

```bash
docker compose -f D:\AI\ai-oneclick\docker-compose.yml down -v
```

再删目录：

- `D:\AI\ai-oneclick` —— 配置和密钥
- `D:\AI\models` —— 模型，几十 GB
- `D:\AI\logs` —— 日志

最后到「设置 → 应用」卸载 **Docker Desktop** 和 **Ollama**。

---

## 免责

本工具只是把一堆开源组件串起来，**不提供任何模型和 API 额度**。
DeepSeek Key 请自行申请，模型和镜像请遵守各自的开源许可。
使用前请确认你的电脑满足上面的要求，出问题先看日志。