# ARM64 Humble 驱动镜像

- 基础镜像：`nagisa1201/commonly:ros2-humble-arm`（直接拉取，不重新构建基础层）。
- 输出镜像：`nagisa1201/commonly:humble_driver_arm`。
- 默认用户 `nagisa`，默认终端 fish，仅支持 ARM64。
- D435i：librealsense **2.56.5 / RSUSB** + realsense-ros **4.56.4**，固定源码提交。
- 保留原有 IMU、底盘、MS200、RoboSense 及 MPC Python 依赖；Livox 继承基础镜像。

## 构建

先确保基础镜像已发布。进入本目录，修改 `build.bash` 顶部的 IMAGE_REPO、TAG；基础镜像和 BUILD_JOBS 在 Dockerfile 顶部修改，然后执行：

```bash
bash build.bash
```

默认只构建并加载本机。显式执行 `bash build.bash --github-action` 会构建并推送。
本地在 Jetson 构建；x64 主机需要预先支持 QEMU ARM64。脚本使用 `--pull` 读取已发布基础镜像。
基础层要包含 `nagisa`、fish/bass 和 `/home/nagisa/packages/ws_livox/install/setup.bash`。
基础层未发布或无权限时，Docker 构建会失败，不会自动重建基础层。

独立 Actions 为 `Jetson · ARM64 驱动镜像`：使用原生 ARM64 runner，调用 `build.bash --github-action` 构建并推送；Dockerfile 内的自检失败会终止构建。
首次先完成基础镜像发布，再运行驱动 workflow；两个 workflow 不互相等待。
PR 只检查，不登录、不发布；若基础镜像是私有仓库，PR 无凭证时不能拉取它。
Secrets 沿用 `DOCKER_HUB_USERNAME` / `DOCKER_HUB_PASSWORD`。

## D435i 使用前必须完成

USB 权限由 **Jetson 宿主机**管理，在镜像里安装规则不会自动修改宿主机。
镜像发布后，在 Jetson 的 Bash 终端执行以下命令导出官方规则，再重新插拔相机：

```bash
docker run --rm --entrypoint cat nagisa1201/commonly:humble_driver_arm /opt/realsense/99-realsense-libusb.rules | sudo tee /etc/udev/rules.d/99-realsense-libusb.rules >/dev/null
sudo udevadm control --reload-rules
sudo udevadm trigger
```

使用 USB 3 数据线和接口。在 Jetson 启动容器（不需要 privileged）：

```bash
docker run --rm -it --network host --ipc host \
  --device-cgroup-rule='c 189:* rmw' \
  -v /dev/bus/usb:/dev/bus/usb \
  -v /run/udev:/run/udev:ro \
  nagisa1201/commonly:humble_driver_arm
```

容器中先执行 `rs-enumerate-devices`，核对相机被识别为 D435i、USB 3 和固件版本。
SDK 2.56.5 当前官方发布页列出的 D400 固件配套要求为 **5.17.0.10 或更新**；
固件不符合时先核实配套版本，不要直接断定是驱动问题。本镜像不自动更新固件。

```bash
ros2 launch realsense2_camera rs_launch.py \
  camera_namespace:=camera camera_name:=d435i \
  enable_color:=true enable_depth:=true \
  rgb_camera.color_profile:=640,480,30 depth_module.depth_profile:=640,480,30 \
  enable_gyro:=true enable_accel:=true gyro_fps:=200 accel_fps:=63 \
  unite_imu_method:=2 align_depth.enable:=true
```

需要确认彩色、深度、`/camera/d435i/imu` 持续输出；仅看到节点启动不代表硬件验收通过。
RSUSB 不需要修改 Tegra 内核；不再安装 apt 的 realsense2-camera/librealsense2，避免两份 SDK 混用。
包含 SDK 命令行工具和 ROS 接口，未启用 CUDA 或 pyrealsense2；Python 可使用 rclpy 订阅 ROS 消息。
`driver-smoke-test` 验证 SDK 版本、ROS 接口、动态库、用户和 fish，不依赖相机。
原 `packages/mcap` 的 x64 CLI 不再复制，MCAP 录包使用 `ros2 bag record -s mcap ...`。

当前验证状态：2026-12-11 基础镜像查询返回 not found，未完成完整 ARM64 镜像编译及 D435i 实机验证。

参考：[SDK 发布说明](https://github.com/realsenseai/librealsense/releases/tag/v2.56.5)、
[ROS wrapper](https://github.com/realsenseai/realsense-ros/releases/tag/4.56.4)、
[官方 Jetson / RSUSB 说明](https://github.com/realsenseai/librealsense/blob/v2.56.5/doc/installation_jetson.md)。
