# nagisa-Docker

这是 nagisa 的 Docker 源码仓库。一个 GitHub 仓库可以包含多个 workflow、多个镜像项目，
并推送到多个 Docker Hub 仓库。GitHub 仓库名与 Docker Hub 仓库名没有一对一限制。

采用**一个镜像项目对应一个 workflow**：各项目分别配置触发目录、架构和发布位置。
有继承关系的基础镜像与应用镜像归在同一项目内，顺序构建。

```text
nagisa-Docker/
├── .github/
│   ├── workflows/
│   │   └── docker_auto_build_push.yml    # 当前只负责 Jetson，保留原文件名
│   ├── images/
│   │   └── jetson.env                   # Jetson 两层镜像的 Docker Hub 地址
│   └── templates/
│       └── single-image.yml.template    # 新项目模板，不自动运行
├── Jetson-Docker/
│   ├── Dockerfile.base                  # ARM64 Humble + nagisa + fish
│   ├── Dockerfile                       # FROM 基础层 + MID360S / D435i
│   └── README.md                        # 构建、部署、设备连接指南
└── README.md
```

## 当前 Jetson 项目

| 内容 | 配置 |
|---|---|
| 架构 | `linux/arm64`，使用 `ubuntu-24.04-arm` 原生 runner |
| 基础镜像 | `nagisa1201/ros:ros2-humble-arm64-base-v0.1.0` |
| 驱动镜像 | `nagisa1201/jetson-drivers:jp6.2.2-humble-mid360s-d435i-v0.1.0` |
| 触发 | `main` 的相关改动、PR 的相关改动、Actions 页面手动运行 |
| 发布 | `main` 上构建和自检成功后推送；PR 和其他分支手动运行只验证 |

镜像名称与构建并行数集中在 [.github/images/jetson.env](.github/images/jetson.env)。
`BASE_IMAGE` 与 `IMAGE` 可以使用不同仓库，也可以使用同一仓库的不同标签。
例如把 `IMAGE` 改为 `nagisa1201/ros:jetson-drivers-v0.1.0`，驱动也会推到 ros 仓库。
标签之间要保持唯一，避免不同项目覆盖同一个标签。

流程为：构建基础层 → 以它为 FROM 构建驱动层 → 无硬件自检 → 登录 → 推送两层。
同一个 job 使用 Docker 默认 builder，第二层读取本次构建的本机基础镜像，
PR 无需先向 Docker Hub 发布基础层。两个 push 是独立操作，并非原子发布；若后者失败，
修复后重新运行即可。版本标签会被后续成功运行覆盖，需要保留旧版本时先改版本标签。

修改 Jetson 目录、jetson.env 或该 workflow 才会自动触发此项目；
未来修改其他项目不会自动重编 Jetson。目录内任何文件变化都会触发，包括 COPY 使用的配置和脚本。
不使用 `HEAD^` 仅比较最后一次提交，因此不会因为一次 push 包含多个提交而漏掉较早的改动。
每次触发 Jetson 项目均按顺序构建两层；目前不做跨运行缓存，首次运行可能较慢。

## 第一次启用 GitHub Actions

1. 在 Docker Hub 准备 `nagisa1201/ros` 和 `nagisa1201/jetson-drivers` 两个仓库，
   或先修改 jetson.env 为你选择的地址。
2. Docker Hub 创建有 **Read & Write** 权限的 access token。
3. GitHub 仓库 → Settings → Secrets and variables → Actions → New repository secret，添加：

   | Secret 名称 | 内容 |
   |---|---|
   | `DOCKER_HUB_USERNAME` | 有目标仓库写权限的 Docker Hub 用户，如 `nagisa1201` |
   | `DOCKER_HUB_PASSWORD` | 上一步的 access token，虽然变量名叫 PASSWORD，建议填 token |

4. 把这些文件提交到 GitHub 的 `main` 分支；相关改动会自动触发。
   也可以在 Actions →「Jetson · Humble 基础镜像与传感器驱动」→ Run workflow，选择 `main`。
5. 成功后查看运行摘要和 Docker Hub 标签，再按 [Jetson 指南](Jetson-Docker/README.md) 部署。

同一账号有权限的多个 Docker Hub 仓库共用这一组 Secrets 即可。
如果以后另一个项目要用不同账号，添加另一对 Secret，并在那个 workflow 中修改引用。
不需要为每个 Docker Hub 仓库创建新的 GitHub 仓库。

当前 Git 分支为 `main`，因此已经修正原来的 `master` 触发条件。
如果以后改默认分支，要同时修改 workflow 的 `on.push.branches` 和登录、推送的 `if` 条件。
本地 `.env` 是 Jetson 手动构建/部署配置，CI 用 jetson.env 生成自己的 `.env`；两者分开，
CI 不继承你的 backssh 私网代理。仅本地改 `.env` 不会改变 GitHub Actions。

## 以后新增一个镜像项目

例如新增 `My-App/`，推到 `nagisa1201/my-app:v0.1.0`：

1. 在仓库根目录添加 `My-App/Dockerfile` 及它需要 COPY 的文件。
2. 复制 [.github/templates/single-image.yml.template](.github/templates/single-image.yml.template)
   到 `.github/workflows/my-app.yml`。workflow 文件必须直接放在 workflows 目录，不能放子目录。
3. 修改新 workflow 的以下字段：

   | 位置 | 怎么改 |
   |---|---|
   | `name` | 新项目的独立名称，避免 concurrency 分组重名 |
   | push 和 PR 两处 `paths` | 项目目录，以及新 workflow 自己的路径 |
   | `env.CONTEXT` | Docker 构建上下文目录 |
   | `env.DOCKERFILE` | Dockerfile 相对仓库根目录的路径 |
   | `env.IMAGE` | 完整 Docker Hub 地址，含用户名/仓库名:标签 |
   | `env.PLATFORMS` | `linux/amd64`、`linux/arm64` 或 `linux/amd64,linux/arm64` |

4. 准备 Docker Hub 目标仓库后提交。Jetson workflow 无需修改。

模板默认 x64 runner 和 x64 单架构；改为 ARM64 或双架构时自动启用 QEMU。
大型 ARM64 源码编译建议像 Jetson 一样使用原生 ARM64 runner。
双架构必须确保 FROM 镜像、下载的二进制和安装脚本均支持两个平台；仅修改 PLATFORMS 不会
把 x64 二进制变成 ARM64。**当前 Jetson Dockerfile 明确只支持 ARM64，不能套用双架构配置。**

模板针对独立单镜像，PR 只执行构建检查，容器运行测试需按应用补充。
如果未来项目也有两层依赖，复制 Jetson workflow 的顺序构建方式并修改目录和配置文件。
如果跨项目共享文件或基础层，要把共享文件路径也纳入对应 workflow 的 paths；
独立 workflow 之间没有隐含执行顺序，也不会自动获取彼此的本机镜像。
项目数量很多、流程稳定后再提取 `workflow_call` 复用公共步骤即可。

## 验证与限制

已做本地 YAML、Shell 和构建流程模拟检查；未在 GitHub runner 真正编译、推送镜像，
也没有用本镜像实测 MID360S / D435i。Actions 运行成功不等于传感器已完成验收。
GitHub runner 的磁盘和内存有限，若出现空间不足或 OOM，应按日志调整 runner 或镜像依赖；
当前默认编译并行数为 2。

参考：[GitHub workflow 语法](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax)、
[ARM64 runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)、
[Docker 默认 builder](https://docs.docker.com/build/builders/drivers/docker/)、
[多架构构建](https://docs.docker.com/build/ci/github-actions/multi-platform/)。
