#!/usr/bin/env bash
# How often does the reader recognise your finger? This test changes nothing.
#
#     fingerprint-test.sh [NUMBER]     10 touches, if you give no number
#
# Touch the reader as you do on the lock screen, with the finger that is refused so often.
# The results also go to ~/.local/state/fingerprint-test.log.
set -u
number=${1:-10}
log=${XDG_STATE_HOME:-$HOME/.local/state}/fingerprint-test.log
mkdir -p "${log%/*}"
good=0 refused=0 unclear=0 failed=0 stop=
trap 'stop=1' INT
echo "Touch the reader once for each number, and lift the finger after the answer. Ctrl+C ends the test."
for ((i = 1; i <= number; i++)); do
    printf '%3d  ' "$i"
    result=$(timeout 30 fprintd-verify 2>&1)
    [ -z "$stop" ] || { echo; break; }
    again=$(grep -c '(not done)' <<< "$result")
    unclear=$((unclear + again))
    case $result in
        *verify-match*) good=$((good + 1)) text="recognised" ;;
        *verify-no-match*) refused=$((refused + 1)) text="NOT recognised" ;;
        *"already claimed"*) failed=$((failed + 1)) text="another program is using the reader" ;;
        *) failed=$((failed + 1)) text="no result: $(tail -n 1 <<< "$result")" ;;
    esac
    [ "$again" = 0 ] || text+=" (before that, $again unclear: $(grep -o 'verify-[a-z-]* (not done)' <<< "$result" | sed 's/verify-//; s/ (not done)//' | sort -u | paste -sd, -))"
    echo "$text"
    sleep 1
done
summary="recognised $good, not recognised $refused, unclear touches $unclear, no result $failed"
echo "$(date '+%F %H:%M')  $summary" >> "$log"
echo "Result: $summary"
