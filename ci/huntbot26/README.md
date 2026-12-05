# HuntBot

An Android accessibility bot for انتقام السلاطين (Revenge of Sultans). It reads the screen with
the accessibility screenshot API, finds the target by template matching on templates calibrated on
the device itself, and taps with accessibility gestures. No stored screen coordinates: everything
is found in the frame it just read.

Phone-only flow: floating panel -> «معايرة» -> the screen is covered by the frame the bot saw ->
tap the target -> confirm the crop -> START.

## Prove the capture path on a device or emulator

This answers the one question that broke v1.1: does the accessibility capture return the screen in
front (the game), or HuntBot's own overlay window?

Requirements
- Android 11 or newer (`AccessibilityService.takeScreenshot` is API 30+). API 33 = Android 13 was
  used for the CI job.
- A booted emulator, or a phone with USB debugging on, visible to `adb devices`.
- JDK 17 and the Android SDK. The gradle wrapper is in the repo, so no gradle install is needed.

One command, from the repo root:

    ./gradlew connectedDebugAndroidTest

No manual setup first: the test enables HuntBot's accessibility service itself with
`settings put secure enabled_accessibility_services com.omega.huntbot/.BotService` and
`accessibility_enabled 1`, and waits up to 15 s for the service.

What it prints

    Starting 3 tests on <device name>
    ...
    BUILD SUCCESSFUL in <n>s

HTML report: `app/build/reports/androidTests/connected/debug/index.html` -> "2 tests, 0 failures".

What a pass means
- `capturedFrameIsTheFrontWindowNotHuntBot` — a debug-only fullscreen activity paints four known
  colour quadrants; the test triggers the real capture, then checks the frame is that activity and
  not HuntBot's window. Two independent proofs: the capture reports `panelAttachedAtShot = false`
  (the panel window was out of the WindowManager when `takeScreenshot` returned), and the pixels
  agree: all four quadrants match and the corner where the panel normally sits (10%, 6%) shows the
  image.
- `captureWithNoPanelAttachedContainsOnlyTheForegroundActivity` — the run path: the panel is
  detached first (as it is for a whole run), and a capture taken then still returns only the
  foreground activity, with `panelAttachedAtShot = false`.
- `tapOnDisplayedImageMapsToSamePointInBitmap` — a tap on the displayed image maps to the same
  pixel in the captured bitmap, and a tap outside the image is clamped inside it.

What a failure means: every failure message names its cause.

| failure text starts with | cause |
| --- | --- |
| `خدمة إمكانية الوصول ما اشتغلتش` | the accessibility service never connected; the adb settings did not take |
| `الالتقاط رجع null. السبب اللي الكود سجّله:` | `takeScreenshot` returned nothing; the code's own reason follows (service not allowed, timeout, `code=N`) |
| `الالتقاط رمى java.lang.X` | `takeScreenshot` threw; the exception class and message follow |
| `اللقطة فاضية: كل البكسلات لون واحد` | the frame is black or empty, so nothing was drawn into it |
| `نافذة HuntBot العائمة ظاهرة في اللقطة نفسها` | the overlay window is in the capture: this is the v1.1 bug |
| `اللقطة مش شاشة الاختبار` | another app was in front, or the test activity never appeared |
| `البانل كان لسه متشال/موجود في الـ WindowManager` | the panel window was still attached when the screenshot returned, so it could be in the frame |
| `الربع ...` | the frame is not the test pattern |

## How the capture avoids our own window

The floating panel is a `TYPE_ACCESSIBILITY_OVERLAY` window with `FLAG_SECURE`. A secure window
appears as a black rectangle in a screenshot, and setting the view to `GONE` leaves the window
attached, so neither is enough. `Capture.shot()` removes the window with `removeViewImmediate` on
the main looper, starts `takeScreenshot` inside a `Choreographer` frame callback, and re-adds the
same `View` with the same `LayoutParams` afterwards, so the log text, collapse state, position and
opacity survive.

## During a run: no window of ours on screen

START detaches the panel window once and it comes back at STOP, so during a run there is no window
of ours to be captured, and no per-shot timing to get right. Control moves to an ongoing,
non-dismissable notification that carries a STOP action and the live counters (captures, taps,
current screen). A notification is not a window, so it can never appear in a capture.

Fallback is automatic, not a setting: if the notification cannot be posted (notifications refused
or disabled) the panel is never detached, and one line is written to the panel log saying so. If
the notification disappears for any reason (its delete intent fires), the run stops and the panel
comes back. A bot running with no stop control would be worse than a flicker.

## Action groups (task engine)

Beyond the hunt, each action group is a `Task`: an ordered list of `Step`s, where every step taps a
calibrated template and can wait for another template as its confirmation. The names are the
calibration slots, so one calibration on his screen works at any size. `TaskRunner` is pure Kotlin:
it logs with معلومة/خطأ, stops on the stop flag, taps nothing when DRY is on, and returns true only
when every step ran and every confirmation appeared.

Groups: gathering (with the gather bonus), alliance (help, donate, treasure), shield, daily (VIP,
quests, event gifts), production (collect, recruit, wall repair). The `مهام` button runs the
gathering group once, through the same engine the tests cover.

`Pacing` is the single source of every delay and tap offset, seeded: inter-tap 900-2200 ms, short
pause 2500-6000 ms (~12% of steps), longer break 20-45 s (~2%), poll 300-600 ms, and tap points
varied inside the button. Natural rhythm, no detection evasion: nothing there touches the network,
the game's security or another account.

## JVM tests (no device needed)

    ./gradlew testDebugUnitTest

20 tests, all on the JVM, no device needed:
- `CoordMathTest` (5): tap-to-bitmap mapping at 1:1 and at half scale, a touch outside the image
  clamped inside, the crop box kept inside the bitmap and centred on the tap.
- `TaskRunnerTest` (8): steps run in order, a missing template stops the task and names it, DRY taps
  nothing, stop ends the task, a failed tap is an error, a confirmation that never appears is an
  error, one that appears later passes, and every group's slots are unique.
- `PacingTest` (7): every delay inside its band, same seed reproduces, different seeds differ, the
  tap point never leaves the button box, zero radius taps the exact point, the reorder is always a
  permutation, and pauses stay occasional (measured ~12% and ~2%).

Report: `app/build/reports/tests/testDebugUnitTest/index.html`.

## CI

`.github/workflows/android-instrumented.yml` runs both suites on an API 33 x86_64 emulator and
uploads the reports as an artifact. It needs a repository with Actions enabled; the debug build
includes x86_64 native libraries for exactly this reason (release ships arm64-v8a only).
