#!/bin/bash

# 获取脚本所在目录
# 获取脚本所在目录的绝对路径
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PARENT_DIR=$(dirname "$SCRIPT_DIR")

echo "脚本目录: $SCRIPT_DIR"
echo "父目录: $PARENT_DIR"

# 设置默认 tag
TAG="ros2-humble-arm-driver-v1.0"

# 从外部传入的 IMAGE_REPO（格式：ghcr.io/user/repo 或 docker.io/user/repo）
IMAGE_REPO="nagisa1201/commonly"

# 组合完整镜像名
IMAGE="$IMAGE_REPO:$TAG"

# 只构建 ARM64
PLATFORMS="linux/arm64"

# 如果传入 --github-action 参数
if [[ "$1" == "--github-action" ]]; then
    echo "构建并推送镜像: $IMAGE"
    docker buildx build --pull \
    --platform "$PLATFORMS" \
    -t "$IMAGE" \
    -f "$SCRIPT_DIR/Dockerfile" \
    --cache-from "type=registry,ref=$IMAGE" \
    --cache-to type=inline \
    "$SCRIPT_DIR" \
    --push
else
    echo "本地构建 $IMAGE"
    docker build --pull --platform "$PLATFORMS" -t "$IMAGE" -f "$SCRIPT_DIR/Dockerfile" "$SCRIPT_DIR"
fi
