#!/usr/bin/env bash
# Counts the signs of a vfio-user command collision in the logs of a fleet's
# GPU and NIC servers, and adds the count to a results file. A server that
# sends a command while QEMU is sending one can have the two cross on their
# one socket (nutanix/libvfio-user#279); either side then logs one of these,
# and the device is usually lost. Runs on the host of the fleet.
#
# usage: collisions.sh RESULTS_FILE
#
# With COLLISIONS_ADVISORY=1 a collision is a warning and the exit status is
# 0: for a job whose heavy step is advisory too, so that the collision that
# ended it does not fail the job. A step that failed for it is in the results.
set -uo pipefail

results=${1:?usage: collisions.sh RESULTS_FILE}
total=0
detail=
for c in $(docker ps -a --format '{{.Names}}' | grep -E -- '-(rocjitsu|ernic)-'); do
    n=$(docker logs "$c" 2>&1 | grep -c -E 'not a command req|Protocol error|could not gather|the client refused')
    [ "$n" = 0 ] && continue
    detail="$detail $c: $n;"
    total=$((total + n))
done
if [ "$total" = 0 ]; then
    printf 'vfio-user collisions\tpass\tnone logged by the GPU or NIC servers\n' >> "$results"
else
    if [ "${COLLISIONS_ADVISORY:-0}" = 1 ]; then
        printf 'vfio-user collisions\twarn\t%s line(s):%s\n' "$total" "${detail%;}" >> "$results"
        echo "::warning title=vfio-user collisions::$total line(s):${detail%;}"
        exit 0
    fi
    printf 'vfio-user collisions\tfail\t%s line(s):%s\n' "$total" "${detail%;}" >> "$results"
    exit 1
fi
