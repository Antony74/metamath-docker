# Metamath command line tools in Docker

A docker image containing the [set.mm](https://github.com/metamath/set.mm) repository and the following command line tools for Metamath:

* [metamath.exe](https://us.metamath.org/index.html#mmprog)
* [metamath-knife](https://github.com/david-a-wheeler/metamath-knife)
* [mmj2](https://github.com/digama0/mmj2)
* [checkmm](https://us.metamath.org/other.html#checkmm)
* [checkmm-ts](https://github.com/Antony74/checkmm-ts)
* [mmverify.py](https://github.com/david-a-wheeler/mmverify.py)
* [metamath-test](https://github.com/david-a-wheeler/metamath-test)
* [hmm - Haskell Metamath verifier](http://home.solcon.nl/mklooster/repos/hmm/)

## Getting started

    git clone https://github.com/Antony74/metamath-docker.git
    cd metamath-docker
    docker build -t akb74/metamath-cmds .
    docker run -it akb74/metamath-cmds

## Getting started with dockerhub

The [dockerhub image](https://hub.docker.com/repository/docker/akb74/metamath-cmds/general) will usually be out of date, but the run command

    docker run -it akb74/metamath-cmds

will pull from dockerhub if you don't have a local build.

## Regression tests

The tests live in the `test` directory and are not run as part of `docker build`. To build the image and run them:

    docker compose -f test/compose.yaml run --rm --build test

This runs each command in [verifier-commands](verifier-commands) against set.mm and expects an exit code of 0. Note that some verifiers (e.g. metamath.exe) exit with 0 even when verification fails, so this mainly checks the advertised commands run, and that every tool is installed and runs.

The regression tests then runs the [metamath-test](https://github.com/david-a-wheeler/metamath-test) suite for all drivers, which checks that each verifier accepts a set of good .mm files and rejects a set of bad ones.

## Security advisories

    docker scout quickview akb74/metamath-cmds

gives a one-line summary of the counts by severity, and

    docker scout cves akb74/metamath-cmds

lists each advisory, grouped by package, with its severity and the version that fixes it.