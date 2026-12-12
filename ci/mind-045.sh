#!/bin/bash
# Arabic tour, then the same tour in the game's own English, on the same APK,
# same device, same screen: the only difference is the device locale, so the
# two frame sets can be compared without arguing about fonts or draw sizes.
# The tour script is copied to /tmp first: it ends by cleaning the workspace
# into an orphan branch, which would delete it before the second run.
set +e
cp "$(dirname "$0")/mind-tour.sh" /tmp/mind-tour.sh
MODE=en bash /tmp/mind-tour.sh
MODE=ar bash /tmp/mind-tour.sh
