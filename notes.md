## Useful commands

`docker build` with `--no-cache` to build from scratch in order to pick up the latests downloads

`docker run` with `--privileged` if you want to use `perf` (not actually currently installed)

`docker image ls` list containers with sizes

## perf

This is for studying the performance of a metamatch command in the context of this Docker container

    sudo perf record -g -- checkmmc set.mm
    perf report

## To test on a different platform

DOCKER_DEFAULT_PLATFORM=linux/arm64 docker compose -f test/compose.yaml run --rm --build test

## To push to hub.docker.com with example tag '6'

docker buildx build --platform linux/amd64,linux/arm64 -t akb74/metamath-cmds:6 -t akb74/metamath-cmds:latest --push .