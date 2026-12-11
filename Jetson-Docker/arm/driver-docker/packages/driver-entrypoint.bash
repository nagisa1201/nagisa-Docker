#!/usr/bin/env bash
set -e
set -o pipefail
source /opt/ros/humble/setup.bash
source /home/nagisa/packages/ws_livox/install/setup.bash
source /home/nagisa/packages/ros_ws/install/setup.bash
if [[ -f /home/nagisa/ros2_ws/install/setup.bash ]]; then
    source /home/nagisa/ros2_ws/install/setup.bash
fi
if [[ $# -eq 0 ]]; then
    set -- /usr/bin/fish
fi
exec "$@"
