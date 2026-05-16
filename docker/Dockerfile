# Khronos ROS2 (Jazzy) Dockerfile
#
# Builds the workspace's source dependencies (hydra, kimera_pgmo, spark_dsg,
# semantic_inference, ianvs, ...). Khronos itself is intentionally NOT cloned
# into the image -- the host source tree is bind-mounted at /home/Khronos by
# docker_compose.yaml and linked into /ros2_ws/src/khronos by entrypoint.sh,
# so local edits are picked up without rebuilding the image.
#
# Image is based on osrf/ros:jazzy-desktop (Ubuntu 24.04). Closed-set
# semantic inference (TensorRT) is NOT enabled; only open-set is supported.

FROM osrf/ros:jazzy-desktop

# ---- User configuration (matched to host user to avoid permission issues) ----
ARG USERNAME=user
ARG UID=1007
ARG GID=1007

ENV DEBIAN_FRONTEND=noninteractive
ENV ROS_DISTRO=jazzy

# ---------------------------------------------------------------------------
# System / build dependencies
# ---------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    cmake \
    sudo \
    build-essential \
    ninja-build \
    pkg-config \
    wget \
    curl \
    python3-vcstool \
    python3-tk \
    python3-pip \
    python3-colcon-common-extensions \
    python3-rosdep \
    python3-virtualenv \
    python3-venv \
    python3-numpy \
    libgflags-dev \
    libgoogle-glog-dev \
    nlohmann-json3-dev \
    libpcl-dev \
    libeigen3-dev \
    libjpeg-dev \
    libtiff-dev \
    libpng-dev \
    libopenexr-dev \
    liblz4-dev \
    libzstd-dev \
    libepoxy-dev \
    libglew-dev \
    libpython3-dev \
    libxkbcommon-dev \
    qtbase5-dev \
    libgl1-mesa-dev \
    libegl1-mesa-dev \
    libwayland-dev \
    libwayland-bin \
    xauth \
    x11-apps \
    mesa-utils \
    libx11-6 \
    libxext6 \
    libxrender1 \
    libxtst6 \
    && rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------
# ROS 2 packages required by Khronos and its dependencies
# ---------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
    ros-${ROS_DISTRO}-gtsam \
    ros-${ROS_DISTRO}-cv-bridge \
    ros-${ROS_DISTRO}-tf2-ros \
    ros-${ROS_DISTRO}-tf2-eigen \
    ros-${ROS_DISTRO}-tf2-geometry-msgs \
    ros-${ROS_DISTRO}-rviz2 \
    ros-${ROS_DISTRO}-pcl-ros \
    ros-${ROS_DISTRO}-pcl-conversions \
    ros-${ROS_DISTRO}-image-transport \
    ros-${ROS_DISTRO}-image-transport-plugins \
    ros-${ROS_DISTRO}-rosbag2 \
    ros-${ROS_DISTRO}-rosbag2-storage-mcap \
    ros-${ROS_DISTRO}-nav-msgs \
    ros-${ROS_DISTRO}-sensor-msgs \
    ros-${ROS_DISTRO}-std-srvs \
    ros-${ROS_DISTRO}-geometry-msgs \
    ros-${ROS_DISTRO}-foxglove-bridge \
    && rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------
# Non-root user matched to the host user (UID/GID) so files written into the
# bind-mounted source tree retain correct ownership.
# ---------------------------------------------------------------------------
RUN if ! getent group ${GID} >/dev/null; then groupadd --gid ${GID} ${USERNAME}; fi && \
    if ! getent passwd ${UID} >/dev/null; then \
        useradd --uid ${UID} --gid ${GID} --create-home --shell /bin/bash ${USERNAME}; \
    fi && \
    echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/${USERNAME} && \
    chmod 0440 /etc/sudoers.d/${USERNAME}

# ---------------------------------------------------------------------------
# Create the colcon workspace and import source dependencies.
#
# We grab the rosinstall from upstream Khronos main, run vcs import, then
# delete the temporary clone. The khronos packages are not present at build
# time -- they are added at container start by entrypoint.sh via a symlink
# from /home/Khronos (bind-mounted by docker_compose).
# ---------------------------------------------------------------------------
RUN mkdir -p /ros2_ws/src
WORKDIR /ros2_ws/src

RUN git clone https://github.com/MIT-SPARK/Khronos.git /tmp/khronos_src && \
    cp /tmp/khronos_src/install/https.rosinstall /ros2_ws/src/khronos.rosinstall && \
    vcs import /ros2_ws/src < /ros2_ws/src/khronos.rosinstall && \
    rm -rf /tmp/khronos_src

# ---------------------------------------------------------------------------
# rosdep: install package-level dependencies for the imported sources.
# We skip the khronos_* packages because they are not in the workspace yet.
# ---------------------------------------------------------------------------
RUN rosdep update
RUN apt-get update && \
    /bin/bash -c "source /opt/ros/${ROS_DISTRO}/setup.bash && \
    rosdep install --from-paths /ros2_ws/src --ignore-src -r -y \
      --skip-keys='khronos khronos_msgs khronos_ros khronos_eval'" && \
    rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------
# Build the dependency workspace (everything except Khronos itself).
# ---------------------------------------------------------------------------
WORKDIR /ros2_ws
RUN /bin/bash -c "source /opt/ros/${ROS_DISTRO}/setup.bash && \
    colcon build --symlink-install \
      --cmake-args -DCMAKE_BUILD_TYPE=Release \
                   -DSEMANTIC_INFERENCE_USE_TRT=OFF"

# ---------------------------------------------------------------------------
# semantic_inference Python venv for open-set segmentation (CLIP + FastSAM).
# --system-site-packages lets the venv see rclpy, cv_bridge, etc.
# Model weights are downloaded on first run (not baked into the image).
# ---------------------------------------------------------------------------
RUN python3 -m virtualenv -p /usr/bin/python3 --system-site-packages \
        /opt/semantic_inference_venv && \
    /opt/semantic_inference_venv/bin/pip install --upgrade pip && \
    /opt/semantic_inference_venv/bin/pip install \
        "spark_config@git+https://github.com/MIT-SPARK/Spark-Config.git" && \
    /opt/semantic_inference_venv/bin/pip install \
        /ros2_ws/src/semantic_inference/semantic_inference[openset] && \
    /opt/semantic_inference_venv/bin/python3 -c "import spark_config"

ENV SEMANTIC_INFERENCE_VENV=/opt/semantic_inference_venv

# ---------------------------------------------------------------------------
# Hand ownership of workspace and venv to the non-root user
# ---------------------------------------------------------------------------
RUN chown -R ${USERNAME}:${USERNAME} /ros2_ws /opt/semantic_inference_venv && \
    touch /home/${USERNAME}/.Xauthority && \
    chown ${USERNAME}:${USERNAME} /home/${USERNAME}/.Xauthority

# Source ROS, the dependency workspace, and the semantic_inference venv in
# every interactive shell. The venv line matters for `docker exec` shells:
# entrypoint.sh only activates the venv for PID 1, so without this any new
# shell would fall back to /usr/bin/python3 and open_set_node would fail to
# import spark_config / clip / etc.
RUN echo "source /opt/ros/${ROS_DISTRO}/setup.bash" >> /home/${USERNAME}/.bashrc && \
    echo "[ -f /ros2_ws/install/setup.bash ] && source /ros2_ws/install/setup.bash" >> /home/${USERNAME}/.bashrc && \
    echo "[ -f /opt/semantic_inference_venv/bin/activate ] && source /opt/semantic_inference_venv/bin/activate" >> /home/${USERNAME}/.bashrc

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

USER ${USERNAME}
WORKDIR /home/${USERNAME}

ENTRYPOINT ["/entrypoint.sh"]
CMD ["bash"]
