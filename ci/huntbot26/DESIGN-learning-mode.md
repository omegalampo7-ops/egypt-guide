# وضع التعلّم (learning mode) — design, 2026-12-05

Goal: the bot arms its own templates from a real screen instead of asking Omega to calibrate four
screens by hand. Approved by main 12:29.

## Trigger
- A task step needs slot `S` and `Templates.has(S)` is false, OR the panel's "تعلّم" button is pressed
  while the user is on a screen.
- The engine does not tap anything for that step until the template is confirmed (DRY for that step).

## Capture
- Full-resolution screenshot through the accessibility service (`takeScreenshot`), which on his phone
  is 1080x2160. Provenance kept: device model, resolution, timestamp, the slot name, and the screen
  signature (the hash of the downscaled full frame) so a template learned on one resolution is never
  silently reused on another.

## Candidate regions
1. If the learner tapped a button (a real touch during learning), the candidate is a box centred on
   that point, sized from the tapped view's bounds when the accessibility node is available, else a
   fixed 2.6x touch-slop box clamped to the screen with a 24 px margin.
2. If nobody tapped, split the frame into candidate boxes around high-contrast clusters (grid sweep,
   keep boxes with edge density above threshold, drop boxes bigger than 30% of the screen).
- Every candidate is clamped to the screen rect and rejected if smaller than 48x24 px.

## Confirmation
- The overlay shows the crop, the proposed slot name in Arabic, and two buttons: «تمام» / «تاني».
- One confirmation per template, ever. Until confirmed the template stays `unconfirmed`, and an
  unconfirmed template can never be the reason for a tap.

## Storage
- Same `Templates` store, one file per slot: the crop PNG + a JSON sidecar (name, source screen hash,
  resolution, confirmed flag, learned-at).
- `Templates.clear()` still wipes everything, so the panel's reset button keeps working.

## Tests (JVM, no device)
- crop bounds: clamped to screen, rejected below minimum size, centred on the tap point.
- candidate sweep: deterministic for a seeded synthetic frame; no candidate outside the screen.
- unconfirmed template never arms a tap (engine returns false and logs the missing slot).
- a template learned at 1080x2160 is not matched on a 720x1280 frame (resolution guard).

## Not in scope
- No detection evasion, no multi-account switching.
- No spending steps: any step that could spend resources stays behind the same gate as today.
