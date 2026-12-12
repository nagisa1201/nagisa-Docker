# syntax=docker/dockerfile:1
# 直接拉取已发布的 Humble 基础镜像，不在这里重新构建基础层。
ARG BASE_IMAGE=nagisa1201/commonly:ros2-humble-arm-v1.0
FROM ${BASE_IMAGE}

USER root
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ARG TARGETARCH
ARG ROS_DISTRO=humble
ARG BUILD_JOBS=2
# RealSense 正式发布版本；避免分支变化。
ARG LIBREALSENSE_VERSION=2.56.5
ARG LIBREALSENSE_COMMIT=38a41441971387197193ad3aeae3cefe6a11f2cb
ARG REALSENSE_ROS_VERSION=4.56.4
ARG REALSENSE_ROS_COMMIT=bafc21080c5c8e259dadbb309797949aee0dd950

RUN test "$TARGETARCH" = arm64 && test "$(dpkg --print-architecture)" = arm64 \
    && test "$ROS_DISTRO" = humble && id nagisa \
    && test -f /home/nagisa/packages/ws_livox/install/setup.bash \
    && test "$BUILD_JOBS" -ge 1

# 先装编译依赖；RealSense SDK 和 ROS wrapper 均从源码安装，不能再混装其 apt 包。
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ca-certificates git curl build-essential cmake pkg-config \
    libusb-1.0-0-dev libudev-dev libssl-dev libcurl4-openssl-dev \
    libpcap-dev libeigen3-dev libpcl-dev libyaml-cpp-dev libfmt-dev \
    libopencv-dev libopencv-contrib-dev \
    python3-dev python3-pip python3-opencv python3-numpy \
    python3-serial python3-zmq python3-crcmod python3-serial-asyncio \
    python3-colcon-common-extensions usbutils udev \
    ros-${ROS_DISTRO}-gps-msgs ros-${ROS_DISTRO}-backward-ros \
    ros-${ROS_DISTRO}-imu-tools ros-${ROS_DISTRO}-rosbag2 \
    ros-${ROS_DISTRO}-rosbag2-storage-mcap \
    ros-${ROS_DISTRO}-cv-bridge ros-${ROS_DISTRO}-image-transport \
    ros-${ROS_DISTRO}-camera-info-manager ros-${ROS_DISTRO}-diagnostic-updater \
    ros-${ROS_DISTRO}-rclcpp-action ros-${ROS_DISTRO}-rclcpp-components \
    ros-${ROS_DISTRO}-rclcpp-lifecycle ros-${ROS_DISTRO}-lifecycle-msgs \
    ros-${ROS_DISTRO}-rosidl-default-generators ros-${ROS_DISTRO}-rosidl-default-runtime \
    ros-${ROS_DISTRO}-foxglove-bridge \
    ros-${ROS_DISTRO}-xacro ros-${ROS_DISTRO}-pcl-conversions \
    docker.io docker-compose \
    && rm -rf /var/lib/apt/lists/*

# 若以后换成装过另一份 RealSense 的基础镜像，提前报错，避免运行时混用动态库。
RUN conflicts=$(dpkg-query -W -f='${Package} ${db:Status-Status}\n' | \
        awk '$2 == "installed" && $1 ~ /^(librealsense2|ros-humble-(librealsense2|realsense2-))/ {print $1}') \
    && if [[ -n "$conflicts" ]]; then printf '基础镜像存在冲突的 RealSense 包：\n%s\n' "$conflicts"; exit 1; fi

# D435i：RSUSB 通过 USBFS 访问彩色、深度和 IMU，不安装宿主机 DKMS/内核补丁。
RUN git clone --depth 1 --branch "v${LIBREALSENSE_VERSION}" https://github.com/realsenseai/librealsense.git /tmp/librealsense \
    && test "$(git -C /tmp/librealsense rev-parse HEAD)" = "$LIBREALSENSE_COMMIT" \
    && cmake -S /tmp/librealsense -B /tmp/librealsense/build \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr/local -DCMAKE_INSTALL_LIBDIR=lib \
        -DFORCE_RSUSB_BACKEND=ON -DBUILD_SHARED_LIBS=ON \
        -DBUILD_WITH_CUDA=OFF -DBUILD_WITH_DDS=OFF \
        -DBUILD_EXAMPLES=OFF -DBUILD_GRAPHICAL_EXAMPLES=OFF -DBUILD_GLSL_EXTENSIONS=OFF \
        -DBUILD_TOOLS=ON -DBUILD_UNIT_TESTS=OFF -DBUILD_RS2_ALL=OFF \
        -DBUILD_PYTHON_BINDINGS=OFF -DCHECK_FOR_UPDATES=OFF -DIMPORT_DEPTH_CAM_FW=OFF \
    && cmake --build /tmp/librealsense/build --parallel "$BUILD_JOBS" \
    && cmake --install /tmp/librealsense/build \
    && ldconfig \
    && mkdir -p /opt/realsense \
    && cp /tmp/librealsense/config/99-realsense-libusb.rules /opt/realsense/ \
    && cp /tmp/librealsense/LICENSE /opt/realsense/librealsense.LICENSE \
    && grep -qx 'FORCE_RSUSB_BACKEND:BOOL=ON' /tmp/librealsense/build/CMakeCache.txt \
    && printf 'librealsense=%s\ncommit=%s\nbackend=RSUSB\n' "$LIBREALSENSE_VERSION" "$LIBREALSENSE_COMMIT" > /opt/realsense/build-info.txt \
    && rm -rf /tmp/librealsense

# 原有 驱动 仍在同一工作空间构建。
WORKDIR /home/nagisa/packages/ros_ws
# COPY packages/hipnuc_imu src/hipnuc_imu
COPY packages/ROS-TCP-Endpoint-ROS2v0.7.0 src/ROS-TCP-Endpoint
RUN git clone --recurse-submodules https://github.com/RoboSense-LiDAR/rslidar_sdk.git src/rslidar_sdk \
    && git clone https://github.com/RoboSense-LiDAR/rslidar_msg.git src/rslidar_msg
COPY packages/rslidar_airy/CMakeLists.txt src/rslidar_sdk/CMakeLists.txt

RUN git clone --depth 1 --branch "$REALSENSE_ROS_VERSION" https://github.com/realsenseai/realsense-ros.git src/realsense-ros \
    && test "$(git -C src/realsense-ros rev-parse HEAD)" = "$REALSENSE_ROS_COMMIT" \
    && cp src/realsense-ros/LICENSE /opt/realsense/realsense-ros.LICENSE \
    && printf 'realsense-ros=%s\ncommit=%s\n' "$REALSENSE_ROS_VERSION" "$REALSENSE_ROS_COMMIT" >> /opt/realsense/build-info.txt \
    && source /opt/ros/${ROS_DISTRO}/setup.bash \
    && CMAKE_BUILD_PARALLEL_LEVEL="$BUILD_JOBS" MAKEFLAGS="-j${BUILD_JOBS}" \
        colcon build --executor sequential \
          --cmake-args -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF \
          -Drealsense2_DIR=/usr/local/lib/cmake/realsense2 \
    && test -x install/realsense2_camera/lib/realsense2_camera/realsense2_camera_node \
    && rm -rf build log src

# 入口脚本保证 docker run IMAGE ros2 ... 也能加载所有驱动，而不只是在交互 fish 中生效。
COPY packages/driver-entrypoint.bash /usr/local/bin/driver-entrypoint
COPY packages/driver-smoke-test.bash /usr/local/bin/driver-smoke-test
RUN chmod 0755 /usr/local/bin/driver-entrypoint /usr/local/bin/driver-smoke-test \
    && usermod --shell /usr/bin/fish nagisa \
    && mkdir -p /home/nagisa/ros2_ws/src \
    && printf '\nsource /home/nagisa/packages/ros_ws/install/setup.bash\nif [ -f /home/nagisa/ros2_ws/install/setup.bash ]; then source /home/nagisa/ros2_ws/install/setup.bash; fi\n' >> /home/nagisa/.bashrc \
    && printf '\nbass source /home/nagisa/packages/ros_ws/install/setup.bash\nif test -f /home/nagisa/ros2_ws/install/setup.bash\n    bass source /home/nagisa/ros2_ws/install/setup.bash\nend\n' >> /home/nagisa/.config/fish/config.fish \
    && chown -R "nagisa:$(id -gn nagisa)" /home/nagisa/packages /home/nagisa/ros2_ws /home/nagisa/.config/fish /home/nagisa/.bashrc

ENV PATH=/home/nagisa/.local/bin:${PATH}
USER nagisa
WORKDIR /home/nagisa/ros2_ws
RUN python3 -m pip install --user --no-cache-dir 'numpy<2' do-mpc casadi matplotlib foxglove-sdk

ENTRYPOINT ["/usr/local/bin/driver-entrypoint"]
CMD ["/usr/bin/fish"]
# 构建阶段验证：SDK 版本、ROS 消息、动态库依赖和默认用户；无需连接相机。
RUN /usr/local/bin/driver-entrypoint /usr/local/bin/driver-smoke-test
