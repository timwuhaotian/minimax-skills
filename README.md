# MiniMax Skills

MiniMax Token Plan 全模态 AI 能力集合，一键安装，自动调用。

## 安装

```bash
npx skills add timwuhaotian/minimax-skills
```

## 支持的能力

| 能力 | 每日额度 | 说明 |
|------|---------|------|
| 📝 文本生成 | 1,500 | 文本对话、内容创作 |
| 🎙️ 语音合成 | 9,000 | 300+ 音色，40+ 语言 |
| 🎵 音乐生成 | 100 | AI 作曲、纯音乐 |
| 🎤 音乐翻唱 | 100 | 风格翻唱、Cover |
| 📝 歌词生成 | 100 | AI 写歌词 |
| 🖼️ 图像生成 | 100 | 文生图、图生图 |
| 👁️ 图片理解 | 150 | 多模态视觉理解 |
| 🔍 网络搜索 | 150 | 联网搜索 |
| 🎬 视频生成 | 异步 | 文生视频、图生视频 |

## 快速开始

安装后，在 Claude Code / Cursor / Windsurf / opencode 等 AI 编程工具中直接使用：

```
生成一张赛博朋克风格的城市夜景图
```

Skill 会自动：
1. 从配置文件发现 API Key
2. 调用对应 API
3. 保存结果到 `~/minimax-output/`

## 手动安装

```bash
# 1. 设置 API Key (可选，脚本会自动发现)
export MINIMAX_API_KEY="sk-cp-xxx"

# 2. 添加到 PATH
ln -sf ~/.agents/skills/minimax-toolkit/scripts/minimax.sh ~/bin/minimax
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc

# 3. 测试
minimax help
```

## API Key 自动发现

脚本会自动从以下位置查找 API Key：
- 环境变量 `MINIMAX_API_KEY`
- opencode 全局配置 `~/.config/opencode/opencode.json`
- Claude Code 配置 `~/.claude/settings.json`
- Shell 配置文件 `~/.zshrc`, `~/.bashrc`
- .env 文件

找不到时会交互式询问并引导保存。

## 许可证

MIT
