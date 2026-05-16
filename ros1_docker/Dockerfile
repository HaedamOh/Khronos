# Use the official ROS Noetic base image
FROM osrf/ros:noetic-desktop

# ---- User configuration (matched to host user to avoid permission issues) ----
ARG USERNAME=user
ARG UID=1001
ARG GID=1001

# Set environment variables
ENV DEBIAN_FRONTEND=noninteractive

# Install necessary dependencies
RUN apt-get update && apt-get install -y \
    git \
    cmake \
    sudo \
    python3-catkin-tools \
    python3-vcstool \
    python3-pip \
    python3-tk \
    build-essential \
    libepoxy-dev \
    libglew-dev \
    libpython3-dev \
    libxkbcommon-dev \
    qtbase5-dev \
    libpcl-dev \
    libgoogle-glog-dev \
    nlohmann-json3-dev \
    xauth \
    x11-apps \
    wget \
    ninja-build \
    pkg-config \
    libgl1-mesa-dev \
    libegl1-mesa-dev \
    libwayland-dev \
    libwayland-bin \
    libjpeg-dev \
    libtiff-dev \
    libpng-dev \
    libopenexr-dev \
    liblz4-dev \
    libzstd-dev

RUN pip3 install wheel

# Create the non-root user matching the host user
RUN groupadd --gid ${GID} ${USERNAME} 2>/dev/null || true && \
    useradd --uid ${UID} --gid ${GID} --create-home --shell /bin/bash ${USERNAME} && \
    echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/${USERNAME} && \
    chmod 0440 /etc/sudoers.d/${USERNAME}

# Create catkin workspace (as root, will chown later)
RUN mkdir -p /catkin_ws/src
WORKDIR /catkin_ws

RUN catkin init && \
    catkin config --extend "/opt/ros/noetic" && \
    catkin config --merge-devel && \
    catkin config --cmake-args -DCMAKE_BUILD_TYPE=RelWithDebInfo

# Install ROS system dependencies
RUN apt update && apt install -y \
  ros-noetic-ros-base \
  ros-noetic-geometry-msgs \
  ros-noetic-sensor-msgs \
  ros-noetic-message-runtime \
  ros-noetic-rosgraph-msgs \
  ros-noetic-rostest \
  ros-noetic-tf2-ros \
  ros-noetic-tf2-eigen \
  ros-noetic-tf-conversions \
  ros-noetic-nav-msgs \
  ros-noetic-rviz \
  ros-noetic-std-msgs \
  ros-noetic-roscpp \
  ros-noetic-cmake-modules \
  ros-noetic-image-transport-plugins \
  ros-noetic-pcl-ros \
  ros-noetic-image-publisher

# OpenGL for Rviz visualization
RUN apt update && apt install -y \
  libgl1-mesa-glx \
  libgl1-mesa-dri \
  mesa-utils \
  libx11-6 \
  libxext6 \
  libxrender1 \
  libxtst6

# Initialize rosdep
RUN if [ ! -f /etc/ros/rosdep/sources.list.d/20-default.list ]; then \
    rosdep init && rosdep fix-permissions && rosdep update; \
    else \
    rosdep fix-permissions && rosdep update; \
    fi

# ---------------------------------------------------------------------------
# Import dependencies
# Clone Khronos to a TEMP path just to extract the rosinstall, then delete it.
# /catkin_ws/src/khronos is intentionally left empty here -- the local source
# is mounted at /home/Khronos and linked in at container start by entrypoint.sh.
# ---------------------------------------------------------------------------
WORKDIR /catkin_ws/src

RUN /bin/bash -c "source /opt/ros/noetic/setup.bash && \
    catkin init && \
    catkin config --extend /opt/ros/noetic && \
    catkin config --cmake-args \
      -DCMAKE_BUILD_TYPE=RelWithDebInfo \
      -DGTSAM_TANGENT_PREINTEGRATION=OFF \
      -DGTSAM_BUILD_WITH_MARCH_NATIVE=OFF \
      -DOPENGV_BUILD_WITH_MARCH_NATIVE=OFF \
      -DSEMANTIC_INFERENCE_USE_TRT=OFF"

RUN git clone https://github.com/MIT-SPARK/Khronos.git /tmp/khronos_src && \
    cd /tmp/khronos_src && git checkout 4e484c4

RUN cp /tmp/khronos_src/install/https.rosinstall /catkin_ws/src/ && \
    vcs import /catkin_ws/src < /catkin_ws/src/https.rosinstall && \
    rm -rf /tmp/khronos_src

WORKDIR /catkin_ws
RUN rosdep update && rosdep fix-permissions && \
    rosdep install --from-paths src --ignore-src -r -y

# [Fix] GTSAM Eigen version mismatch -- use apt package instead
RUN rm -rf /catkin_ws/src/gtsam && \
    apt-get update && \
    apt-get install -y \
      ros-noetic-gtsam \
      libgoogle-glog-dev \
      nlohmann-json3-dev && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /catkin_ws/src
RUN git clone https://github.com/ethz-asl/glog_catkin.git && \
    git clone https://github.com/ethz-asl/gflags_catkin.git

# ---------------------------------------------------------------------------
# Pangolin (specific version for Ubuntu 20.04)
# [Fix] kimera_vio_ros linker errors: -lpango_core / -lpango_display
# ---------------------------------------------------------------------------
RUN rm -rf /catkin_ws/src/pangolin && apt-get update

RUN git clone --recursive https://github.com/stevenlovegrove/Pangolin.git \
        /catkin_ws/src/Pangolin && \
    cd /catkin_ws/src/Pangolin && git checkout v0.9.2

RUN find /catkin_ws/src/Pangolin -type f -name 'CMakeLists.txt' -exec sed -i \
    -e 's/-Werror//g' \
    -e 's/-Wno-deprecated-register//g' \
    -e 's/-Wno-null-pointer-subtraction//g' \
    -e 's/-Wno-null-pointer-arithmetic//g' {} +

RUN yes | bash /catkin_ws/src/Pangolin/scripts/install_prerequisites.sh required

WORKDIR /catkin_ws/src/Pangolin
RUN mkdir -p build && \
    cd build && \
    cmake .. -DCMAKE_BUILD_TYPE=Release && \
    make -j$(nproc) && \
    make install

# ---------------------------------------------------------------------------
# Build semantic_inference_ros (TRT disabled; does not depend on Khronos)
# ---------------------------------------------------------------------------
WORKDIR /catkin_ws
RUN /bin/bash -c "source /opt/ros/noetic/setup.bash && \
    catkin build semantic_inference_ros --no-status"

# ---------------------------------------------------------------------------
# semantic_inference Python venv for open-set segmentation (CLIP + FastSAM)
# --system-site-packages lets the venv see rospy, cv_bridge, etc.
# Model weights are downloaded on first run (not baked into the image).
# ---------------------------------------------------------------------------
RUN apt-get update && apt-get install -y python3-virtualenv && \
    rm -rf /var/lib/apt/lists/*

RUN python3 -m virtualenv -p /usr/bin/python3 --system-site-packages \
        /opt/semantic_inference_venv && \
    /opt/semantic_inference_venv/bin/pip install --upgrade pip && \
    /opt/semantic_inference_venv/bin/pip install \
        /catkin_ws/src/semantic_inference/semantic_inference[openset]

ENV SEMANTIC_INFERENCE_VENV=/opt/semantic_inference_venv
ENV PYTHONPATH=/opt/semantic_inference_venv/lib/python3.8/site-packages

# ---------------------------------------------------------------------------
# Hand ownership of workspace and venv to the non-root user
# ---------------------------------------------------------------------------
RUN chown -R ${USERNAME}:${USERNAME} /catkin_ws /opt/semantic_inference_venv && \
    touch /home/${USERNAME}/.Xauthority && \
    chown ${USERNAME}:${USERNAME} /home/${USERNAME}/.Xauthority

# Source ROS, catkin workspace, and semantic_inference venv in every shell
RUN echo "source /opt/ros/noetic/setup.bash" >> /home/${USERNAME}/.bashrc && \
    echo "[ -f /catkin_ws/devel/setup.bash ] && source /catkin_ws/devel/setup.bash" >> /home/${USERNAME}/.bashrc && \
    echo "export PYTHONPATH=/opt/semantic_inference_venv/lib/python3.8/site-packages:\$PYTHONPATH" >> /home/${USERNAME}/.bashrc

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

USER ${USERNAME}
WORKDIR /home/${USERNAME}

ENTRYPOINT ["/entrypoint.sh"]
CMD ["bash"]
