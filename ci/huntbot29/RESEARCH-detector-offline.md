# Detector test on his own footage (Revenge of Sultans, video-c68c7668.mp4, 576x1280, 102.5 s)

Algorithm: normalised cross-correlation (TM_CCOEFF_NORMED) over a multi-scale sweep, the same call the
app makes (OpenCV matchTemplate). Threshold 0.80, identical to the app. Frames: 1 per second, full
resolution, 103 frames.

## Test 1 - calibrate on frame 0 (the «دخول» button of the hunt screen), detect over all 103 frames

| t (s) | score | tap it would make | decision |
|---|---|---|---|
| 0 | 1.0 | (295,912) | TAP |
| 1 | 0.5069 | (170,548) | skip |
| 2 | 0.5069 | (193,548) | skip |
| 3 | 0.5069 | (142,548) | skip |
| 4 | 0.4605 | (282,398) | skip |
| 5 | 0.4592 | (282,398) | skip |
| 6 | 0.4592 | (282,398) | skip |
| 7 | 0.4592 | (282,398) | skip |
| 8 | 0.4552 | (282,398) | skip |
| 9 | 0.4554 | (281,398) | skip |

All later frames: max score 0.5069, so no tap. Taps in total: 1 (frame 0 only, score 1.0000, at 295,912).

## Test 2 - calibrate on frame 30 (the X button, a static control), detect over frames 30-102

| t (s) | score | tap it would make | decision |
|---|---|---|---|
| 30 | 1.0 | (515,40) | TAP |
| 31 | 0.9943 | (515,40) | TAP |
| 32 | 0.9947 | (515,40) | TAP |
| 33 | 0.9947 | (515,40) | TAP |
| 34 | 0.9947 | (515,40) | TAP |
| 35 | 0.9947 | (515,40) | TAP |
| 36 | 0.9932 | (515,40) | TAP |
| 37 | 0.9931 | (515,40) | TAP |
| 38 | 0.9932 | (515,40) | TAP |
| 39 | 0.9932 | (515,40) | TAP |

73 frames: taps 68, min 0.4940, median 0.9941, max 1.0000.

## Test 3 - calibrate on a moving element (the crossbow), same 73 frames

taps 1, min 0.2237, median 0.2514, max 1.0000.
This is why a moving object is not a gate: its score collapses the moment it moves.

## What this proves and what it does not
- Proves: on his real footage, a template taken from one frame is found on later frames at 0.99+ when
  the control is still on screen, and stays at 0.45-0.51 when it is gone. The 0.80 threshold separates
  the two cleanly, with no tuning.
- Proves: a static control is a stable template; a moving object is not.
- Does not prove: behaviour on his phone at 1080x2160 (different rendering and scale), and nothing about
  taps actually landing in the game. That still needs his phone.
