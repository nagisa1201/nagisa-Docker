# nagisa-Docker

一个 GitHub 仓库管理多个镜像目录，每个镜像有独立的 workflow 和 `build.bash`，可以推送到不同的 Docker Hub 仓库。

## 当前目录

```text
.github/
├── workflows/
│   ├── docker_auto_build_push_jetson.yml
│   └── docker_auto_build_push_jetson_driver.yml
└── templates/
    └── single-image-repo.yml.template
Jetson-Docker/arm/
├── ros2-humble-base/     # Dockerfile、build.bash、packages
├── driver-docker/       # Dockerfile、build.bash、packages
└── voxel-slam/
```



## 镜像配置与构建

| 配置 | 修改位置 |
|---|---|
| Docker Hub 仓库 | 对应目录 `build.bash` 中的 `IMAGE_REPO` |
| 镜像标签 | 对应目录 `build.bash` 中的 `TAG` |
| 构建架构 | 对应目录 `build.bash` 中的 `PLATFORMS`；当前 Jetson 镜像仅 ARM64 |
| 驱动继承的基础镜像 | `driver-docker/Dockerfile` 中的 `ARG BASE_IMAGE` |
| 驱动编译并行数 | `driver-docker/Dockerfile` 中的 `ARG BUILD_JOBS` |
| 登录账号与凭据 | GitHub 仓库 Actions Secrets |

当前基础镜像为 `nagisa1201/commonly:ros2-humble-arm-v1.0`，驱动镜像为 `nagisa1201/commonly:ros2-humble-arm-driver-v1.0`。实际发布位置以各自的 `build.bash` 为准。

在对应镜像目录执行：

```bash
# 本地构建，不推送
bash build.bash

# 构建并推送，需要事先登录 Docker Hub
bash build.bash --github-action
```

两个 Jetson workflow 使用原生 `ubuntu-24.04-arm` runner，直接调用上述脚本。镜像仓库和标签不在 workflow 中重复配置，也不依赖脚本输出 `steps.build.outputs.image`。

**先发布基础镜像，再构建驱动镜像。** 驱动通过 `FROM` 拉取已发布的基础镜像；两个 workflow 独立运行，没有自动等待或联动关系。修改基础镜像的发布地址后，需要同步修改驱动 Dockerfile 的 `BASE_IMAGE`。同时触发两个 workflow 不保证基础镜像先完成。

## GitHub Actions

在 GitHub 仓库的 Settings → Secrets and variables → Actions 中设置：

| Secret | 内容 |
|---|---|
| `DOCKER_HUB_USERNAME` | 有目标仓库写权限的 Docker Hub 用户名 |
| `DOCKER_HUB_PASSWORD` | Docker Hub 的访问令牌，需有推送权限 |

同一账号有权限的多个 Docker Hub 仓库可以共用这组 Secrets。其他项目若使用不同账号，添加另一组 Secrets 并修改对应 workflow 的引用。

| 场景 | 行为 |
|---|---|
| 推送到 `main`，修改对应镜像目录或 workflow 文件 | 登录、构建并推送 |
| PR 修改对应路径 | 只构建，不登录、不推送 |
| 手动选择 `main` 运行 | 登录、构建并推送 |
| 手动选择其他分支运行 | 只构建 |
| 直接推送到其他分支 | 当前 `push` 配置不会触发 |

修改 `.github/templates/` 不会自动更新现有 workflow，也不会触发 Jetson 镜像构建。修改默认分支名称时，要同步调整 `push.branches` 和登录、构建步骤的 `if` 条件。

## 新增镜像项目

1. 新建镜像目录，例如 `My-App/`，放入 `Dockerfile`、`build.bash` 和所需构建文件。
2. 沿用现有 `build.bash` 格式，修改 `IMAGE_REPO`、`TAG` 和 `PLATFORMS`，保留“带 `--github-action` 推送、不带参数只构建”的行为。
3. 将 [.github/templates/single-image-repo.yml.template](.github/templates/single-image-repo.yml.template) 复制到 `.github/workflows/my-app.yml`。
4. 修改 workflow 的 `name`、push 和 PR 两处 `paths`、`defaults.run.working-directory`。workflow 必须直接放在 `.github/workflows/` 下。
5. 确认 Docker Hub 凭据对目标仓库有写权限后，提交并推送。

模板默认 ARM64，与当前 Jetson 流程一致。如果新项目是 x64，同步调整：

| 位置 | x64 配置 |
|---|---|
| workflow 的 `runs-on` | `ubuntu-24.04` |
| runner 检查 | `test "$(uname -m)" = x86_64`，并修改步骤名称 |
| `build.bash` 的 `PLATFORMS` | `linux/amd64` |


