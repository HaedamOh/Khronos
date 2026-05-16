#!/bin/bash
set -e

# Docker volumes are only available at runtime, not during 'docker build'.
# Link the host-mounted local Khronos source into the catkin workspace here,
# so 'catkin build' inside the container builds the local code, not a stale clone.
if [ -d "/home/Khronos" ] && [ ! -e "/catkin_ws/src/khronos" ]; then
    ln -sf /home/Khronos /catkin_ws/src/khronos
    echo "[entrypoint] Linked /home/Khronos -> /catkin_ws/src/khronos"
fi

source /opt/ros/noetic/setup.bash

# Source the built catkin workspace if it exists.
if [ -f /catkin_ws/devel/setup.bash ]; then
    source /catkin_ws/devel/setup.bash
fi

# Activate the semantic_inference venv so its Python packages (CLIP, FastSAM, etc.)
# are visible to all ROS nodes launched from this shell.
source /opt/semantic_inference_venv/bin/activate

exec "$@"
