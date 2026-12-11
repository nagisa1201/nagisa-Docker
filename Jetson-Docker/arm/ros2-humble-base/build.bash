#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

# 在这里改默认仓库和标签；也可用环境变量覆盖。
IMAGE_REPO=${IMAGE_REPO:-nagisa1201/commonly}
TAG=${TAG:-ros2-humble-arm-$(date +%Y%m%d)}
STABLE_TAG=${STABLE_TAG:-ros2-humble-arm}
USER_UID=${USER_UID:-1000}
USER_GID=${USER_GID:-$USER_UID}
IMAGE="$IMAGE_REPO:$TAG"
STABLE_IMAGE="$IMAGE_REPO:$STABLE_TAG"

# 本地和 Actions 都只构建 ARM64。x64 主机需要预先配置 QEMU。
# 默认加载到本机，不推送；显式 --github-action 才直接推送。
case "${1:-}" in
    '') output=--load ;;
    --github-action) output=--push ;;
    *) echo "用法：bash build.bash [--github-action]" >&2; exit 2 ;;
esac
[[ $# -le 1 ]] || { echo '参数过多。' >&2; exit 2; }

printf '构建 ARM64 镜像：%s\n固定标签：%s\n' "$IMAGE" "$STABLE_IMAGE"
args=(--platform linux/arm64
    --build-arg USERNAME=nagisa
    --build-arg "USER_UID=$USER_UID"
    --build-arg "USER_GID=$USER_GID"
    -f "$SCRIPT_DIR/Dockerfile"
    -t "$IMAGE"
    --cache-from "type=registry,ref=$STABLE_IMAGE"
    --cache-to type=inline)
if [[ "$STABLE_IMAGE" != "$IMAGE" ]]; then
    args+=(-t "$STABLE_IMAGE")
fi
docker buildx build "${args[@]}" "$output" "$SCRIPT_DIR"

# 仅成功构建后，向 GitHub Actions 传递本次实际使用的标签。
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    printf 'image=%s\nstable_image=%s\n' "$IMAGE" "$STABLE_IMAGE" >> "$GITHUB_OUTPUT"
fi
