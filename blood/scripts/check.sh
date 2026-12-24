#!/bin/sh
set -eu

export PATH=/home/servitrum/.blood/toolchains/v0.0.20:$PATH
export XDG_CACHE_HOME=/tmp/blood-cache
export BLOOD_CC=/tmp/blood-cc.sh

cd "$(dirname "$0")/.."
blood test "$@"
blood check "$@"
