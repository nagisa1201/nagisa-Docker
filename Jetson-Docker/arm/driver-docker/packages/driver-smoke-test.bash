#!/usr/bin/env bash
set -Eeuo pipefail
trap 'printf "Driver smoke test failed at line %s (exit %s)\n" "$LINENO" "$?" >&2' ERR
[[ $(dpkg --print-architecture) == arm64 ]]
[[ $(id -un) == nagisa ]]
[[ $(getent passwd nagisa | cut -d: -f7) == /usr/bin/fish ]]
command -v rs-enumerate-devices >/dev/null
for package in livox_ros_driver2 realsense2_camera realsense2_camera_msgs realsense2_description \
        rosbag2_storage_mcap compressed_image_transport foxglove_bridge launch_xml; do
    printf 'Checking ROS package: %s\n' "$package"
    ros2 pkg prefix "$package"
done
printf 'Checking Foxglove Bridge executable and XML launch file\n'
[[ -x "$(ros2 pkg prefix foxglove_bridge)/lib/foxglove_bridge/foxglove_bridge" ]]
ros2 launch foxglove_bridge foxglove_bridge_launch.xml --show-args >/dev/null
python3 - <<'PY'
import ctypes
import cv2
import numpy
import serial
from realsense2_camera_msgs.msg import RGBD
from livox_ros_driver2.msg import CustomMsg
sdk = ctypes.CDLL('/usr/local/lib/librealsense2.so')
sdk.rs2_get_api_version.argtypes = [ctypes.POINTER(ctypes.c_void_p)]
sdk.rs2_get_api_version.restype = ctypes.c_int
error = ctypes.c_void_p()
assert sdk.rs2_get_api_version(ctypes.byref(error)) == 25605
assert not error.value
print('RealSense SDK 2.56.5, OpenCV/NumPy and ROS interfaces OK')
PY
prefix=$(ros2 pkg prefix realsense2_camera)
node="$prefix/lib/realsense2_camera/realsense2_camera_node"
component="$prefix/lib/librealsense2_camera.so"
printf 'Checking RealSense node and component library\n'
[[ -x "$node" ]] || { printf 'Missing executable: %s\n' "$node" >&2; exit 1; }
[[ -f "$component" ]] || { printf 'Missing component: %s\n' "$component" >&2; exit 1; }
for binary in "$node" "$component"; do
    printf 'Checking dependencies: %s\n' "$binary"
    links=$(ldd "$binary")
    if [[ "$links" == *'not found'* ]]; then
        printf 'Unresolved dependencies for %s:\n%s\n' "$binary" "$links" >&2
        exit 1
    fi
done
# ROS 2 节点通过 class_loader 加载组件；SDK 依赖在组件库上。
if ! grep -Eq 'librealsense2[^ ]* => /usr/local/lib/' <<< "$links"; then
    printf 'RealSense component must resolve its SDK from /usr/local/lib:\n%s\n' "$links" >&2
    exit 1
fi
printf 'Checking RSUSB backend\n'
grep -qx 'backend=RSUSB' /opt/realsense/build-info.txt
printf 'Checking fish and ROS environment\n'
fish -c 'type -q bass; and ros2 pkg prefix realsense2_camera'
printf '%s\n' 'Driver image checks passed. Camera streaming still requires hardware validation.'
