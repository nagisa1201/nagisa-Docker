#!/bin/bash

# 获取脚本所在目录
SCRIPT_DIR=$(dirname "$0")

# 设置默认 tag
TAG="ros2-humble-arm+$(date +%Y%m%d)"

# 从外部传入的 IMAGE_REPO（格式：ghcr.io/user/repo 或 docker.io/user/repo）
IMAGE_REPO=${IMAGE_REPO:-nagisa1201/commonly}

# 组合完整镜像名
IMAGE="$IMAGE_REPO:$TAG"

# 只构建 ARM64
PLATFORMS="linux/arm64"

# 如果传入 --github-action 参数
if [[ "$1" == "--github-action" ]]; then
    echo "构建并推送镜像: $IMAGE"
    docker buildx build \
    --platform "$PLATFORMS" \
    -t "$IMAGE" \
    -f "$SCRIPT_DIR/Dockerfile" \
    --cache-from "type=registry,ref=$IMAGE" \
    --cache-to type=inline \
    "$SCRIPT_DIR" \
    --push
else
    echo "本地构建 $IMAGE"
    docker build --platform "$PLATFORMS" -t "$IMAGE" "$SCRIPT_DIR"
fi
