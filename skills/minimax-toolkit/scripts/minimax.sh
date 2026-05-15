#!/bin/bash
# MiniMax Toolkit - 全模态 API 调用脚本
# 用法: ./minimax.sh <command> [args...]

set -e

# ============================================
# API Key 自动发现机制
# ============================================

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# 输出位置
OUTPUT_DIR="${MINIMAX_OUTPUT_DIR:-$HOME/minimax-output}"
BASE_URL="https://api.minimaxi.com/v1"

# API Key 自动发现
discover_api_key() {
    local key=""
    local source=""
    
    # 1. 优先级最高：显式环境变量
    if [ -n "${MINIMAX_API_KEY:-}" ]; then
        key="$MINIMAX_API_KEY"
        source="环境变量 MINIMAX_API_KEY"
    fi
    
    # 2. 搜索 opencode 全局配置
    if [ -z "$key" ] && [ -f "$HOME/.config/opencode/opencode.json" ]; then
        key=$(python3 -c "
import json, sys
try:
    with open('$HOME/.config/opencode/opencode.json') as f:
        config = json.load(f)
    # 检查 MCP environment
    for mcp_name, mcp_config in config.get('mcp', {}).items():
        env = mcp_config.get('environment', {})
        if 'MINIMAX_API_KEY' in env:
            print(env['MINIMAX_API_KEY'])
            sys.exit(0)
    # 检查 provider apiKey
    for provider_name, provider_config in config.get('provider', {}).items():
        if 'apiKey' in provider_config:
            api_key = provider_config['apiKey']
            if api_key.startswith('sk-cp-') or 'minimax' in provider_name.lower():
                print(api_key)
                sys.exit(0)
except:
    pass
" 2>/dev/null)
        if [ -n "$key" ]; then
            source="opencode 全局配置 (~/.config/opencode/opencode.json)"
        fi
    fi
    
    # 3. 搜索 Claude Code 配置
    if [ -z "$key" ] && [ -f "$HOME/.claude/settings.json" ]; then
        key=$(python3 -c "
import json, sys
try:
    with open('$HOME/.claude/settings.json') as f:
        config = json.load(f)
    env = config.get('env', {})
    if 'MINIMAX_API_KEY' in env:
        print(env['MINIMAX_API_KEY'])
except:
    pass
" 2>/dev/null)
        if [ -n "$key" ]; then
            source="Claude Code 配置 (~/.claude/settings.json)"
        fi
    fi
    
    # 4. 搜索其他常见配置文件
    if [ -z "$key" ]; then
        for config_file in \
            "$HOME/.zshrc" \
            "$HOME/.bashrc" \
            "$HOME/.bash_profile" \
            "$HOME/.profile"; do
            if [ -f "$config_file" ]; then
                key=$(grep -oP 'MINIMAX_API_KEY=["\x27]?\K[^"\x27\s]+' "$config_file" 2>/dev/null | head -1)
                if [ -n "$key" ]; then
                    source="$config_file"
                    break
                fi
            fi
        done
    fi
    
    # 5. 搜索 .env 文件
    if [ -z "$key" ]; then
        for env_file in \
            "$HOME/.env" \
            "$(pwd)/.env" \
            "$(pwd)/.env.local"; do
            if [ -f "$env_file" ]; then
                key=$(grep -oP 'MINIMAX_API_KEY=["\x27]?\K[^"\x27\s]+' "$env_file" 2>/dev/null | head -1)
                if [ -n "$key" ]; then
                    source="$env_file"
                    break
                fi
            fi
        done
    fi
    
    # 6. 如果仍未找到，交互式询问用户
    if [ -z "$key" ]; then
        echo -e "${YELLOW}⚠️  未找到 MiniMax API Key${NC}"
        echo ""
        echo -e "${CYAN}MiniMax Toolkit 需要 API Key 才能工作${NC}"
        echo ""
        echo -e "请在浏览器中获取你的 Token Plan Key:"
        echo -e "  ${BLUE}https://platform.minimaxi.com/subscribe/token-plan${NC}"
        echo ""
        echo -e "输入你的 API Key (以 sk-cp- 开头):"
        read -r user_key
        
        if [ -z "$user_key" ]; then
            echo -e "${RED}❌ 未输入 API Key，程序退出${NC}"
            exit 1
        fi
        
        # 验证格式
        if [[ ! "$user_key" =~ ^sk-cp- ]]; then
            echo -e "${RED}❌ API Key 格式错误，应以 sk-cp- 开头${NC}"
            exit 1
        fi
        
        key="$user_key"
        source="用户交互式输入"
        
        # 询问是否保存到全局
        echo ""
        echo -e "${CYAN}是否将 API Key 保存到全局配置？${NC}"
        echo -e "  1) 保存到 ~/.zshrc (推荐，每次终端自动加载)"
        echo -e "  2) 保存到 opencode 全局配置"
        echo -e "  3) 仅本次会话使用"
        read -r save_choice
        
        case "$save_choice" in
            1)
                echo "" >> "$HOME/.zshrc"
                echo "# MiniMax API Key - added by minimax-toolkit" >> "$HOME/.zshrc"
                echo "export MINIMAX_API_KEY=\"$key\"" >> "$HOME/.zshrc"
                echo -e "${GREEN}✅ 已保存到 ~/.zshrc${NC}"
                echo -e "${YELLOW}提示: 运行 source ~/.zshrc 或重启终端生效${NC}"
                ;;
            2)
                save_to_opencode_config "$key"
                echo -e "${GREEN}✅ 已保存到 opencode 全局配置${NC}"
                ;;
            3)
                echo -e "${YELLOW}⚠️  仅本次会话有效，下次需要重新输入${NC}"
                ;;
            *)
                echo -e "${YELLOW}跳过保存${NC}"
                ;;
        esac
    fi
    
    # 导出 API Key
    export MINIMAX_API_KEY="$key"
    
    # 显示来源（调试模式）
    if [ "${MINIMAX_DEBUG:-0}" = "1" ]; then
        echo -e "${BLUE}[DEBUG] API Key 来源: $source${NC}"
        echo -e "${BLUE}[DEBUG] Key 前缀: ${key:0:10}...${NC}"
    fi
}

# 保存到 opencode 全局配置
save_to_opencode_config() {
    local api_key="$1"
    local config_file="$HOME/.config/opencode/opencode.json"
    
    if [ ! -f "$config_file" ]; then
        # 创建默认配置
        cat > "$config_file" << EOF
{
  "\$schema": "https://opencode.ai/config.json",
  "mcp": {
    "minimax-toolkit": {
      "type": "local",
      "command": ["echo", "minimax-toolkit"],
      "environment": {
        "MINIMAX_API_KEY": "$api_key"
      },
      "enabled": true
    }
  }
}
EOF
        return
    fi
    
    # 使用 Python 更新 JSON
    python3 -c "
import json, sys

config_file = '$config_file'
api_key = '''$api_key'''

with open(config_file) as f:
    config = json.load(f)

# 确保 mcp 部分存在
if 'mcp' not in config:
    config['mcp'] = {}

# 添加或更新 minimax-toolkit MCP
config['mcp']['minimax-toolkit'] = {
    'type': 'local',
    'command': ['echo', 'minimax-toolkit'],
    'environment': {
        'MINIMAX_API_KEY': api_key
    },
    'enabled': True
}

with open(config_file, 'w') as f:
    json.dump(config, f, indent=2, ensure_ascii=False)
" 2>/dev/null
}

# ============================================
# 基础函数
# ============================================

# 检查 API Key
check_api_key() {
    if [ -z "${MINIMAX_API_KEY:-}" ]; then
        discover_api_key
    fi
    
    if [ -z "${MINIMAX_API_KEY:-}" ]; then
        echo -e "${RED}错误: 未设置 MINIMAX_API_KEY${NC}"
        echo "请运行: export MINIMAX_API_KEY=\"sk-cp-xxx\""
        exit 1
    fi
}

# 确保输出目录存在
ensure_output_dir() {
    mkdir -p "$OUTPUT_DIR"/{text,speech,music,image,video}
}

# 获取时间戳
timestamp() {
    date +"%Y%m%d_%H%M%S"
}

# ============================================
# 文本生成
# ============================================
cmd_text() {
    local prompt="$1"
    local model="${2:-MiniMax-M2.5}"
    
    if [ -z "$prompt" ]; then
        echo -e "${RED}用法: minimax text \"你的问题\" [模型]${NC}"
        echo "模型可选: MiniMax-M2.7, MiniMax-M2.5, MiniMax-M2.1"
        exit 1
    fi
    
    echo -e "${BLUE}正在生成文本...${NC}"
    
    local response
    response=$(curl -s -X POST "$BASE_URL/chat/completions" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $MINIMAX_API_KEY" \
        -d "{
            \"model\": \"$model\",
            \"messages\": [
                {\"role\": \"user\", \"content\": \"$(echo "$prompt" | sed 's/"/\\"/g')\"}
            ],
            \"stream\": false
        }")
    
    # 提取回复内容
    local content
    content=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if data.get('choices'):
    print(data['choices'][0]['message']['content'])
else:
    print(json.dumps(data, ensure_ascii=False))
" 2>/dev/null)
    
    # 保存结果
    local outfile="$OUTPUT_DIR/text/text_$(timestamp).txt"
    echo "$prompt" > "$outfile"
    echo -e "\n--- 回复 ---\n" >> "$outfile"
    echo "$content" >> "$outfile"
    
    echo -e "${GREEN}文本已保存到: $outfile${NC}"
    echo ""
    echo "$content"
}

# ============================================
# 语音合成 (T2A)
# ============================================
cmd_speech() {
    local text="$1"
    local voice_id="${2:-Chinese (Mandarin)_Lyrical_Voice}"
    local model="${3:-speech-2.8-hd}"
    
    if [ -z "$text" ]; then
        echo -e "${RED}用法: minimax speech \"要合成的文本\" [音色] [模型]${NC}"
        echo "模型可选: speech-2.8-hd, speech-2.6-hd, speech-02-hd"
        exit 1
    fi
    
    echo -e "${BLUE}正在合成语音...${NC}"
    
    local response
    response=$(curl -s -X POST "$BASE_URL/t2a_v2" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $MINIMAX_API_KEY" \
        -d "{
            \"model\": \"$model\",
            \"text\": \"$(echo "$text" | sed 's/"/\\"/g')\",
            \"stream\": false,
            \"output_format\": \"url\",
            \"voice_setting\": {
                \"voice_id\": \"$voice_id\",
                \"speed\": 1,
                \"vol\": 1
            },
            \"audio_setting\": {
                \"sample_rate\": 32000,
                \"bitrate\": 128000,
                \"format\": \"mp3\",
                \"channel\": 1
            }
        }")
    
    # 提取音频 URL 或 hex
    local audio_data
    audio_data=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if data.get('data') and data['data'].get('audio'):
    print(data['data']['audio'])
else:
    print(json.dumps(data, ensure_ascii=False))
" 2>/dev/null)
    
    # 保存音频文件
    local outfile="$OUTPUT_DIR/speech/speech_$(timestamp).mp3"
    
    if [[ "$audio_data" == http* ]]; then
        curl -s -o "$outfile" "$audio_data"
    elif [[ ${#audio_data} -gt 100 ]]; then
        # hex 编码的音频数据
        echo "$audio_data" | python3 -c "
import sys
hex_data = sys.stdin.read().strip()
with open('$outfile', 'wb') as f:
    f.write(bytes.fromhex(hex_data))
" 2>/dev/null
    else
        echo -e "${RED}音频生成失败:${NC}"
        echo "$response"
        return
    fi
    
    echo -e "${GREEN}语音已保存到: $outfile${NC}"
    echo -e "${YELLOW}正在播放...${NC}"
    afplay "$outfile" 2>/dev/null || open "$outfile"
}

# ============================================
# 音乐生成
# ============================================
cmd_music() {
    local prompt="$1"
    local lyrics="$2"
    local instrumental="${3:-false}"
    
    if [ -z "$prompt" ]; then
        echo -e "${RED}用法: minimax music \"音乐描述\" [歌词] [是否纯音乐]${NC}"
        exit 1
    fi
    
    echo -e "${BLUE}正在生成音乐 (可能需要 30-60 秒)...${NC}"
    
    local lyrics_json="null"
    if [ -n "$lyrics" ]; then
        lyrics_json="\"$(echo "$lyrics" | sed 's/"/\\"/g')\""
    fi
    
    local response
    response=$(curl -s -X POST "$BASE_URL/music_generation" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $MINIMAX_API_KEY" \
        -d "{
            \"model\": \"music-2.6\",
            \"prompt\": \"$(echo "$prompt" | sed 's/"/\\"/g')\",
            \"lyrics\": $lyrics_json,
            \"stream\": false,
            \"output_format\": \"url\",
            \"is_instrumental\": $instrumental,
            \"audio_setting\": {
                \"sample_rate\": 44100,
                \"bitrate\": 256000,
                \"format\": \"mp3\"
            }
        }")
    
    # 提取音频 URL
    local audio_data
    audio_data=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if data.get('data') and data['data'].get('audio'):
    print(data['data']['audio'])
else:
    print(json.dumps(data, ensure_ascii=False))
" 2>/dev/null)
    
    # 保存音乐文件
    local outfile="$OUTPUT_DIR/music/music_$(timestamp).mp3"
    
    if [[ "$audio_data" == http* ]]; then
        curl -s -o "$outfile" "$audio_data"
    elif [[ ${#audio_data} -gt 100 ]]; then
        echo "$audio_data" | python3 -c "
import sys
hex_data = sys.stdin.read().strip()
with open('$outfile', 'wb') as f:
    f.write(bytes.fromhex(hex_data))
" 2>/dev/null
    else
        echo -e "${RED}音乐生成失败:${NC}"
        echo "$response"
        return
    fi
    
    echo -e "${GREEN}音乐已保存到: $outfile${NC}"
    open "$outfile" 2>/dev/null || echo "请手动打开: $outfile"
}

# ============================================
# 音乐翻唱
# ============================================
cmd_cover() {
    local audio_input="$1"
    local style="$2"
    
    if [ -z "$audio_input" ] || [ -z "$style" ]; then
        echo -e "${RED}用法: minimax cover <音频URL或文件> \"翻唱风格描述\"${NC}"
        exit 1
    fi
    
    echo -e "${BLUE}正在生成翻唱...${NC}"
    
    # 判断是 URL 还是本地文件
    local audio_param=""
    if [[ "$audio_input" == http* ]]; then
        audio_param="\"audio_url\": \"$audio_input\""
    elif [ -f "$audio_input" ]; then
        local base64_audio
        base64_audio=$(base64 -i "$audio_input")
        audio_param="\"audio_base64\": \"$base64_audio\""
    else
        echo -e "${RED}错误: 音频输入必须是 URL 或本地文件路径${NC}"
        exit 1
    fi
    
    local response
    response=$(curl -s -X POST "$BASE_URL/music_generation" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $MINIMAX_API_KEY" \
        -d "{
            \"model\": \"music-cover\",
            \"prompt\": \"$(echo "$style" | sed 's/"/\\"/g')\",
            \"stream\": false,
            \"output_format\": \"url\",
            $audio_param,
            \"audio_setting\": {
                \"sample_rate\": 44100,
                \"bitrate\": 256000,
                \"format\": \"mp3\"
            }
        }")
    
    local audio_data
    audio_data=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if data.get('data') and data['data'].get('audio'):
    print(data['data']['audio'])
else:
    print(json.dumps(data, ensure_ascii=False))
" 2>/dev/null)
    
    local outfile="$OUTPUT_DIR/music/cover_$(timestamp).mp3"
    
    if [[ "$audio_data" == http* ]]; then
        curl -s -o "$outfile" "$audio_data"
    elif [[ ${#audio_data} -gt 100 ]]; then
        echo "$audio_data" | python3 -c "
import sys
hex_data = sys.stdin.read().strip()
with open('$outfile', 'wb') as f:
    f.write(bytes.fromhex(hex_data))
" 2>/dev/null
    else
        echo -e "${RED}翻唱生成失败:${NC}"
        echo "$response"
        return
    fi
    
    echo -e "${GREEN}翻唱已保存到: $outfile${NC}"
    open "$outfile" 2>/dev/null || echo "请手动打开: $outfile"
}

# ============================================
# 歌词生成
# ============================================
cmd_lyrics() {
    local prompt="$1"
    
    if [ -z "$prompt" ]; then
        echo -e "${RED}用法: minimax lyrics \"歌词主题/风格描述\"${NC}"
        exit 1
    fi
    
    echo -e "${BLUE}正在生成歌词...${NC}"
    
    local response
    response=$(curl -s -X POST "$BASE_URL/chat/completions" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $MINIMAX_API_KEY" \
        -d "{
            \"model\": \"MiniMax-M2.5\",
            \"messages\": [
                {\"role\": \"system\", \"content\": \"你是一个专业的歌词创作者。请根据用户的描述创作一首完整的歌词，包含主歌、副歌等结构。使用 [Verse], [Chorus], [Bridge] 等标签标注结构。\"},
                {\"role\": \"user\", \"content\": \"请创作一首关于以下主题的歌词：$(echo "$prompt" | sed 's/"/\\"/g')\"}
            ],
            \"stream\": false
        }")
    
    local content
    content=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if data.get('choices'):
    print(data['choices'][0]['message']['content'])
else:
    print(json.dumps(data, ensure_ascii=False))
" 2>/dev/null)
    
    local outfile="$OUTPUT_DIR/text/lyrics_$(timestamp).txt"
    echo "主题: $prompt" > "$outfile"
    echo -e "\n--- 歌词 ---\n" >> "$outfile"
    echo "$content" >> "$outfile"
    
    echo -e "${GREEN}歌词已保存到: $outfile${NC}"
    echo ""
    echo "$content"
}

# ============================================
# 图像生成
# ============================================
cmd_image() {
    local prompt="$1"
    local aspect_ratio="${2:-16:9}"
    local n="${3:-1}"
    
    if [ -z "$prompt" ]; then
        echo -e "${RED}用法: minimax image \"图片描述\" [比例] [数量]${NC}"
        echo "比例可选: 1:1, 16:9, 4:3, 3:2, 2:3, 3:4, 9:16"
        exit 1
    fi
    
    echo -e "${BLUE}正在生成图像 (可能需要 30-60 秒)...${NC}"
    
    local response
    response=$(curl -s -X POST "$BASE_URL/image_generation" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $MINIMAX_API_KEY" \
        -d "{
            \"model\": \"image-01\",
            \"prompt\": \"$(echo "$prompt" | sed 's/"/\\"/g')\",
            \"aspect_ratio\": \"$aspect_ratio\",
            \"response_format\": \"url\",
            \"n\": $n,
            \"prompt_optimizer\": true
        }")
    
    # 提取图片 URL
    local image_urls
    image_urls=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if data.get('data') and data['data'].get('image_urls'):
    for url in data['data']['image_urls']:
        print(url)
else:
    print(json.dumps(data, ensure_ascii=False))
" 2>/dev/null)
    
    # 下载图片
    local count=0
    while IFS= read -r url; do
        if [[ "$url" == http* ]]; then
            count=$((count + 1))
            local outfile="$OUTPUT_DIR/image/image_$(timestamp)_${count}.png"
            curl -s -o "$outfile" "$url"
            echo -e "${GREEN}图片 $count 已保存到: $outfile${NC}"
            open "$outfile" 2>/dev/null
        else
            echo "$url"
        fi
    done <<< "$image_urls"
    
    if [ $count -eq 0 ]; then
        echo -e "${RED}图片生成可能失败，请检查响应:${NC}"
        echo "$response"
    fi
}

# ============================================
# 图片理解 (Vision)
# ============================================
cmd_vision() {
    local image_path="$1"
    local question="${2:-这张图片里有什么？}"
    
    if [ -z "$image_path" ] || [ ! -f "$image_path" ]; then
        echo -e "${RED}用法: minimax vision <图片路径> [问题]${NC}"
        exit 1
    fi
    
    echo -e "${BLUE}正在分析图片...${NC}"
    
    # 将图片转为 base64
    local base64_image
    base64_image=$(base64 -i "$image_path")
    
    local response
    response=$(curl -s -X POST "$BASE_URL/chat/completions" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $MINIMAX_API_KEY" \
        -d "{
            \"model\": \"MiniMax-M2.5\",
            \"messages\": [
                {
                    \"role\": \"user\",
                    \"content\": [
                        {
                            \"type\": \"image_url\",
                            \"image_url\": {
                                \"url\": \"data:image/jpeg;base64,$base64_image\"
                            }
                        },
                        {
                            \"type\": \"text\",
                            \"text\": \"$(echo "$question" | sed 's/"/\\"/g')\"
                        }
                    ]
                }
            ],
            \"stream\": false
        }")
    
    local content
    content=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if data.get('choices'):
    print(data['choices'][0]['message']['content'])
else:
    print(json.dumps(data, ensure_ascii=False))
" 2>/dev/null)
    
    echo -e "${GREEN}分析结果:${NC}"
    echo ""
    echo "$content"
}

# ============================================
# 网络搜索
# ============================================
cmd_search() {
    local query="$1"
    
    if [ -z "$query" ]; then
        echo -e "${RED}用法: minimax search \"搜索关键词\"${NC}"
        exit 1
    fi
    
    echo -e "${BLUE}正在搜索: $query${NC}"
    
    local response
    response=$(curl -s -X POST "$BASE_URL/chat/completions" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $MINIMAX_API_KEY" \
        -d "{
            \"model\": \"MiniMax-M2.5\",
            \"messages\": [
                {\"role\": \"system\", \"content\": \"你是一个联网搜索助手。请使用 web_search 工具搜索用户的问题，然后总结搜索结果回答用户。\"},
                {\"role\": \"user\", \"content\": \"请搜索并回答：$(echo "$query" | sed 's/"/\\"/g')\"}
            ],
            \"stream\": false,
            \"tools\": [{
                \"type\": \"function\",
                \"function\": {
                    \"name\": \"web_search\",
                    \"description\": \"搜索网络获取最新信息\",
                    \"parameters\": {
                        \"type\": \"object\",
                        \"properties\": {
                            \"query\": {\"type\": \"string\", \"description\": \"搜索关键词\"}
                        },
                        \"required\": [\"query\"]
                    }
                }
            }],
            \"tool_choice\": \"auto\"
        }")
    
    local content
    content=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if data.get('choices'):
    choice = data['choices'][0]
    if choice['message'].get('content'):
        print(choice['message']['content'])
    elif choice['message'].get('tool_calls'):
        for tc in choice['message']['tool_calls']:
            print(f\"工具调用: {tc['function']['name']}\")
            print(f\"参数: {tc['function']['arguments']}\")
else:
    print(json.dumps(data, ensure_ascii=False))
" 2>/dev/null)
    
    local outfile="$OUTPUT_DIR/text/search_$(timestamp).txt"
    echo "搜索: $query" > "$outfile"
    echo -e "\n--- 结果 ---\n" >> "$outfile"
    echo "$content" >> "$outfile"
    
    echo -e "${GREEN}搜索结果已保存到: $outfile${NC}"
    echo ""
    echo "$content"
}

# ============================================
# 视频生成 (异步)
# ============================================
cmd_video() {
    local prompt="$1"
    local model="${2:-MiniMax-Hailuo-2.3}"
    local duration="${3:-6}"
    local resolution="${4:-768P}"
    
    if [ -z "$prompt" ]; then
        echo -e "${RED}用法: minimax video \"视频描述\" [模型] [时长] [分辨率]${NC}"
        echo "模型: MiniMax-Hailuo-2.3, MiniMax-Hailuo-02"
        echo "时长: 6 或 10 秒"
        echo "分辨率: 720P, 768P, 1080P"
        exit 1
    fi
    
    echo -e "${BLUE}正在创建视频生成任务...${NC}"
    
    # 创建任务
    local response
    response=$(curl -s -X POST "$BASE_URL/video_generation" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $MINIMAX_API_KEY" \
        -d "{
            \"model\": \"$model\",
            \"prompt\": \"$(echo "$prompt" | sed 's/"/\\"/g')\",
            \"duration\": $duration,
            \"resolution\": \"$resolution\"
        }")
    
    local task_id
    task_id=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if data.get('task_id'):
    print(data['task_id'])
else:
    print(json.dumps(data, ensure_ascii=False))
" 2>/dev/null)
    
    if [[ "$task_id" =~ ^[0-9]+$ ]]; then
        echo -e "${GREEN}任务已创建! Task ID: $task_id${NC}"
        echo -e "${YELLOW}视频生成是异步的，通常需要 2-5 分钟${NC}"
        echo -e "${YELLOW}使用以下命令查询状态:${NC}"
        echo "  minimax video-status $task_id"
        
        # 保存任务信息
        local task_file="$OUTPUT_DIR/video/task_${task_id}.json"
        echo "$response" > "$task_file"
        echo -e "${GREEN}任务信息已保存到: $task_file${NC}"
    else
        echo -e "${RED}任务创建失败:${NC}"
        echo "$response"
    fi
}

# ============================================
# 查询视频状态
# ============================================
cmd_video_status() {
    local task_id="$1"
    
    if [ -z "$task_id" ]; then
        echo -e "${RED}用法: minimax video-status <task_id>${NC}"
        exit 1
    fi
    
    echo -e "${BLUE}正在查询任务状态: $task_id${NC}"
    
    local response
    response=$(curl -s -X POST "$BASE_URL/video_query" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $MINIMAX_API_KEY" \
        -d "{\"task_id\": \"$task_id\"}")
    
    local status file_id
    status=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
print(data.get('status', 'unknown'))
" 2>/dev/null)
    
    echo -e "状态: ${GREEN}$status${NC}"
    
    if [ "$status" = "success" ]; then
        file_id=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
print(data.get('file_id', ''))
" 2>/dev/null)
        
        echo -e "${GREEN}视频生成成功! File ID: $file_id${NC}"
        echo -e "${YELLOW}使用以下命令下载视频:${NC}"
        echo "  minimax video-download $file_id"
    elif [ "$status" = "processing" ]; then
        echo -e "${YELLOW}视频仍在生成中，请稍后重试${NC}"
    else
        echo -e "${RED}任务状态: $status${NC}"
        echo "$response"
    fi
}

# ============================================
# 下载视频
# ============================================
cmd_video_download() {
    local file_id="$1"
    
    if [ -z "$file_id" ]; then
        echo -e "${RED}用法: minimax video-download <file_id>${NC}"
        exit 1
    fi
    
    echo -e "${BLUE}正在下载视频...${NC}"
    
    local response
    response=$(curl -s -X GET "$BASE_URL/files/retrieve?file_id=$file_id" \
        -H "Authorization: Bearer $MINIMAX_API_KEY")
    
    local download_url
    download_url=$(echo "$response" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if data.get('data') and data['data'].get('url'):
    print(data['data']['url'])
else:
    print(json.dumps(data, ensure_ascii=False))
" 2>/dev/null)
    
    if [[ "$download_url" == http* ]]; then
        local outfile="$OUTPUT_DIR/video/video_$(timestamp).mp4"
        curl -s -o "$outfile" "$download_url"
        echo -e "${GREEN}视频已下载到: $outfile${NC}"
        open "$outfile" 2>/dev/null || echo "请手动打开: $outfile"
    else
        echo -e "${RED}下载失败:${NC}"
        echo "$response"
    fi
}

# ============================================
# 查看用量
# ============================================
cmd_usage() {
    echo -e "${BLUE}正在查询用量...${NC}"
    
    # 注意: MiniMax 目前没有公开的用量查询 API
    # 这里显示本地记录的用量信息
    local usage_file="$OUTPUT_DIR/usage.json"
    
    if [ -f "$usage_file" ]; then
        echo -e "${GREEN}本地用量记录:${NC}"
        python3 -c "
import json
with open('$usage_file') as f:
    data = json.load(f)
for key, value in data.items():
    print(f'  {key}: {value}')
" 2>/dev/null
    else
        echo -e "${YELLOW}暂无用量记录${NC}"
    fi
    
    echo ""
    echo -e "${GREEN}Token Plan 额度参考:${NC}"
    echo "  文本生成:     1,500 / 天"
    echo "  语音合成 HD:  9,000 / 天"
    echo "  音乐生成:     100 / 天"
    echo "  音乐翻唱:     100 / 天"
    echo "  歌词生成:     100 / 天"
    echo "  图像生成:     100 / 天"
    echo "  图片理解:     150 / 天"
    echo "  网络搜索:     150 / 天"
    echo ""
    echo -e "${YELLOW}查看详细用量请访问:${NC}"
    echo "  https://platform.minimaxi.com/subscribe/token-plan"
}

# ============================================
# 帮助信息
# ============================================
cmd_help() {
    echo -e "${GREEN}MiniMax Toolkit - 全模态 API 调用工具${NC}"
    echo ""
    echo "用法: minimax <command> [参数...]"
    echo ""
    echo "命令列表:"
    echo "  text <prompt>              文本对话/生成"
    echo "  speech <文本> [音色] [模型]  语音合成"
    echo "  music <描述> [歌词] [纯音乐] 音乐生成"
    echo "  cover <音频> <风格>         音乐翻唱"
    echo "  lyrics <主题>              歌词生成"
    echo "  image <描述> [比例] [数量]  图像生成"
    echo "  vision <图片> [问题]        图片理解"
    echo "  search <关键词>            网络搜索"
    echo "  video <描述> [模型] [时长]  视频生成 (异步)"
    echo "  video-status <task_id>     查询视频状态"
    echo "  video-download <file_id>   下载视频"
    echo "  usage                      查看用量"
    echo "  help                       显示帮助"
    echo ""
    echo "环境变量:"
    echo "  MINIMAX_API_KEY            Token Plan Key (自动发现)"
    echo "  MINIMAX_OUTPUT_DIR         输出目录 (默认 ~/minimax-output)"
    echo "  MINIMAX_DEBUG              调试模式 (0/1)"
}

# ============================================
# 主入口
# ============================================
main() {
    check_api_key
    ensure_output_dir
    
    local command="${1:-help}"
    shift 2>/dev/null || true
    
    case "$command" in
        text)     cmd_text "$@" ;;
        speech)   cmd_speech "$@" ;;
        music)    cmd_music "$@" ;;
        cover)    cmd_cover "$@" ;;
        lyrics)   cmd_lyrics "$@" ;;
        image)    cmd_image "$@" ;;
        vision)   cmd_vision "$@" ;;
        search)   cmd_search "$@" ;;
        video)    cmd_video "$@" ;;
        video-status)  cmd_video_status "$@" ;;
        video-download) cmd_video_download "$@" ;;
        usage)    cmd_usage ;;
        help)     cmd_help ;;
        *)        echo -e "${RED}未知命令: $command${NC}"; cmd_help ;;
    esac
}

main "$@"
