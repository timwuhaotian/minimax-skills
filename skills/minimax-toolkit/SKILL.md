---
name: minimax-toolkit
description: MiniMax Token Plan 全模态调用工具。当用户提到生成图片、合成语音、创作音乐、生成视频、图片理解、网络搜索、歌词创作、音乐翻唱等需求时自动触发。支持文本、语音合成、音乐生成、音乐翻唱、歌词生成、图像生成、图片理解、网络搜索、视频生成。自动从 opencode/Claude/环境变量发现 API Key，保存到本地文件，不浪费每日额度。
user-invocable: true
---

# MiniMax Toolkit Skill

一键调用 MiniMax Token Plan 所有模态能力，不浪费每日额度。

## 自动触发规则

当用户提到以下任何需求时，**立即调用此 skill**：

| 用户提到 | 触发命令 |
|----------|---------|
| "生成图片"、"画一张"、"生成图像"、"做张图" | `minimax image` |
| "合成语音"、"朗读"、"转语音"、"TTS" | `minimax speech` |
| "创作音乐"、"生成音乐"、"写首歌" | `minimax music` |
| "翻唱"、"cover" | `minimax cover` |
| "写歌词"、"生成歌词" | `minimax lyrics` |
| "看图"、"图片理解"、"描述图片" | `minimax vision` |
| "搜索"、"联网搜索"、"查一下" | `minimax search` |
| "生成视频"、"做视频" | `minimax video` |
| "MiniMax"、"minimax" | 根据上下文判断具体能力 |

## 安装

### 方式一：通过 skills.sh (推荐)

```bash
npx skills add <owner>/minimax-skills
```

### 方式二：添加到 PATH

```bash
# 1. 创建 bin 目录 (如果不存在)
mkdir -p ~/bin

# 2. 创建软链接
ln -sf ~/.config/opencode/skills/minimax-toolkit/scripts/minimax.sh ~/bin/minimax

# 3. 添加到 PATH (写入 ~/.zshrc)
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc

# 4. 测试
minimax help
```

### 方式三：直接使用完整路径

```bash
chmod +x ~/.config/opencode/skills/minimax-toolkit/scripts/minimax.sh
~/.config/opencode/skills/minimax-toolkit/scripts/minimax.sh help
```

## API Key 自动发现

脚本会自动从以下位置查找 API Key (按优先级)：

1. **环境变量** `MINIMAX_API_KEY`
2. **opencode 全局配置** `~/.config/opencode/opencode.json` (MCP environment)
3. **Claude Code 配置** `~/.claude/settings.json`
4. **Shell 配置文件** `~/.zshrc`, `~/.bashrc`, `~/.bash_profile`
5. **.env 文件** `~/.env`, `./.env`, `./.env.local`

如果所有位置都找不到，会**交互式询问用户输入**，并提供保存到全局的选项。

## 使用方式

### 在 opencode 中直接使用

用户可以用自然语言描述需求，Skill 会自动调用对应 API：

```
# 图像生成
用户: 生成一张赛博朋克风格的城市夜景图
AI: [调用 minimax image "赛博朋克风格的城市夜景，霓虹灯，雨夜"]

# 语音合成
用户: 把"你好，欢迎来到 MiniMax"合成语音
AI: [调用 minimax speech "你好，欢迎来到 MiniMax"]

# 音乐生成
用户: 创作一首关于春天的流行音乐
AI: [调用 minimax music "流行音乐，春天，温暖，希望"]

# 歌词生成
用户: 写一首关于失恋的歌词
AI: [调用 minimax lyrics "失恋的悲伤歌曲"]

# 图片理解
用户: 这张图片里有什么？[附带图片]
AI: [调用 minimax vision <图片路径> "这张图片里有什么？"]

# 视频生成
用户: 生成一个猫在草地上跑步的视频
AI: [调用 minimax video "一只猫在绿色草地上跑步，阳光明媚"]
```

### 直接调用脚本

```bash
# 文本
minimax text "什么是量子计算？"

# 语音
minimax speech "你好世界"

# 音乐
minimax music "流行音乐，春天，温暖"

# 翻唱
minimax cover "https://example.com/song.mp3" "爵士风格"

# 歌词
minimax lyrics "关于失恋的悲伤歌曲"

# 图片
minimax image "一只在樱花树下的猫"

# 图片理解
minimax vision /path/to/image.jpg "描述这张图片"

# 搜索
minimax search "最新 AI 新闻"

# 视频
minimax video "一只猫在草地上跑步"
minimax video-status <task_id>
minimax video-download <file_id>

# 用量
minimax usage
```

## 支持的能力

| 命令 | 功能 | 额度 | API |
|------|------|------|-----|
| `text <prompt>` | 文本对话/生成 | 1,500/天 | `/v1/chat/completions` |
| `speech <text>` | 语音合成 (T2A) | 9,000/天 | `/v1/t2a_v2` |
| `music <prompt>` | 音乐生成 | 100/天 | `/v1/music_generation` |
| `cover <audio> <style>` | 音乐翻唱 | 100/天 | `/v1/music_generation` |
| `lyrics <prompt>` | 歌词生成 | 100/天 | text API |
| `image <prompt>` | 图像生成 | 100/天 | `/v1/image_generation` |
| `vision <image> <q>` | 图片理解 | 150/天 | text API (多模态) |
| `search <query>` | 网络搜索 | 150/天 | text API + tools |
| `video <prompt>` | 视频生成 | 异步 | `/v1/video_generation` |

## 输出位置

所有生成内容自动保存到 `~/minimax-output/` 目录：

```
~/minimax-output/
├── text/          # 文本输出 (.txt)
├── speech/        # 语音输出 (.mp3)
├── music/         # 音乐输出 (.mp3)
├── image/         # 图片输出 (.png)
├── video/         # 视频输出 (.mp4)
└── usage.json     # 用量记录
```

## 音色列表 (语音合成)

常用系统音色：

| 音色 ID | 说明 |
|---------|------|
| `Chinese (Mandarin)_Lyrical_Voice` | 中文抒情女声 |
| `Chinese (Mandarin)_HK_Flight_Attendant` | 港式空姐音 |
| `English_Graceful_Lady` | 英文优雅女声 |
| `English_Insightful_Speaker` | 英文知性男声 |
| `Japanese_Whisper_Belle` | 日文低语女声 |

查看完整列表: https://platform.minimaxi.com/faq/system-voice-id

## 环境变量

| 变量 | 说明 | 必填 |
|------|------|------|
| `MINIMAX_API_KEY` | Token Plan Key (自动发现) | 否 |
| `MINIMAX_OUTPUT_DIR` | 输出目录 (默认 ~/minimax-output) | 否 |
| `MINIMAX_DEBUG` | 调试模式 (0/1) | 否 |

## API 文档

- 文本: https://platform.minimaxi.com/docs/api-reference/text-openai-api
- 语音: https://platform.minimaxi.com/docs/api-reference/speech-t2a-http
- 音乐: https://platform.minimaxi.com/docs/api-reference/music-generation
- 图像: https://platform.minimaxi.com/docs/api-reference/image-generation-t2i
- 视频: https://platform.minimaxi.com/docs/api-reference/video-generation-t2v

## 注意事项

1. **Token Plan Key 与按量付费 Key 独立**，确保使用正确的 Key
2. **视频生成是异步的**，需要先创建任务，再查询状态，最后下载
3. **URL 有效期 24 小时**，生成后及时下载
4. **额度每日重置**，注意不同模态的重置时间不同
5. **API Key 自动发现**，首次使用会引导保存
