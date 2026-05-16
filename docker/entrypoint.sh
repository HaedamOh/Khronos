#!/bin/bash
set -e

# Docker volumes only exist at runtime, not at image build time. The host
# Khronos checkout is bind-mounted at /home/Khronos; link it into the colcon
# workspace so `colcon build` operates on the local source.
if [ -d "/home/Khronos" ] && [ ! -e "/ros2_ws/src/khronos" ]; then
    ln -sf /home/Khronos /ros2_ws/src/khronos
    echo "[entrypoint] Linked /home/Khronos -> /ros2_ws/src/khronos"
fi

source /opt/ros/${ROS_DISTRO}/setup.bash

# Source the pre-built dependency workspace if present.
if [ -f /ros2_ws/install/setup.bash ]; then
    source /ros2_ws/install/setup.bash
fi

# Activate the semantic_inference venv so its Python packages (CLIP, FastSAM)
# are visible to all ROS 2 nodes launched from this shell.
if [ -f /opt/semantic_inference_venv/bin/activate ]; then
    source /opt/semantic_inference_venv/bin/activate
fi

# First-time-in-this-container hint: khronos packages still need to be built.
if [ ! -d "/ros2_ws/install/khronos_ros" ]; then
    cat <<'EOF'
[entrypoint] Khronos packages are not yet built in this container.
            To build them:

              cd /ros2_ws
              colcon build --symlink-install \
                  --packages-select khronos khronos_msgs khronos_ros khronos_eval \
                  --cmake-args -DCMAKE_BUILD_TYPE=Release
              source install/setup.bash

[entrypoint] Headless visualization (no RViz needed):

              ros2 run foxglove_bridge foxglove_bridge

            Then open Foxglove Studio on your laptop and connect to:
              ws://<this-server-ip>:8765

EOF
fi

exec "$@"
