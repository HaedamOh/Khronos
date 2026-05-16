.PHONY: build run up exec remote-build remote-run remote-up remote-exec

LOCAL_DOCKER_COMPOSE_PATH=docker/docker_compose.yaml
# REMOTE_DOCKER_COMPOSE_PATH=.docker-remote/docker_compose.yaml

SERVICE=khronos

export UID := $(shell id -u)
export GID := $(shell id -g)

# ----- Local Commands -----
# Build image 
local-build:
	docker compose -f $(LOCAL_DOCKER_COMPOSE_PATH) build $(SERVICE)

# Start creating the container
local-start:
	@if [ -n "$$DISPLAY" ]; then xhost +local:docker; else echo "[local-start] DISPLAY not set; skipping xhost (headless mode -- use Foxglove Bridge for viz)"; fi
	docker compose -f $(LOCAL_DOCKER_COMPOSE_PATH) up  $(SERVICE)

# Start creating the container
local-up:
	@if [ -n "$$DISPLAY" ]; then xhost +local:docker; else echo "[local-up] DISPLAY not set; skipping xhost (headless mode -- use Foxglove Bridge for viz)"; fi
	docker compose -f $(LOCAL_DOCKER_COMPOSE_PATH) up --build

# Run foxglove_bridge inside the running container (headless visualization)
local-foxglove:
	docker exec -it $$(docker compose -f $(LOCAL_DOCKER_COMPOSE_PATH) ps -q $(SERVICE)) \
		bash -c "source /opt/ros/jazzy/setup.bash && [ -f /ros2_ws/install/setup.bash ] && source /ros2_ws/install/setup.bash; ros2 run foxglove_bridge foxglove_bridge"

# if there is container running, it will attach to it 
local-exec:
	docker exec -it $$(docker compose -f $(LOCAL_DOCKER_COMPOSE_PATH) ps -q $(SERVICE)) bash

# ----- Remote Commands -----
remote-build:
	docker compose -f $(REMOTE_DOCKER_COMPOSE_PATH) build $(SERVICE)

remote-run:
	docker compose -f $(REMOTE_DOCKER_COMPOSE_PATH) up $(SERVICE)

remote-up:
	docker compose -f $(REMOTE_DOCKER_COMPOSE_PATH) up --build

remote-exec:
	docker exec -it $$(docker compose -f $(REMOTE_DOCKER_COMPOSE_PATH) ps -q $(SERVICE)) bash
