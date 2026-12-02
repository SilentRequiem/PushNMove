# Live Demo Guide — AI-03.2

## Device preparation

Use a real iPhone with camera permission enabled for the camera path. Simulator testing can exercise library/file import and deterministic generation, but must not be reported as physical-camera recognition.

## Three demonstrations

1. Simple subject: capture or import the red apple. Show Vision concepts and confidence, choose Fruit, generate, run solver analysis, then Play Puzzle or Watch Solution.
2. Detailed flower image: run the same image once in Pixel Art Mode and once in Smart Generation. The former demonstrates faithful low-resolution sampling; the latter selects Flower and composes petals, a center, stem, and leaves without allowing background colors to dominate.
3. Multiple subjects: import the butterfly-on-flower photo. Show Butterfly and Flower candidates, select Butterfly, choose a variation, and compare the result with selecting Flower. Do not silently choose an unrelated concept.

For each result, show the original preview, detected concepts, selected concept, analysis method, structural status, and solver status. Use Open in Editor when a visual adjustment is needed. Only call a puzzle verified after the existing solver reports a verified solution; otherwise present it as an editable draft.

## Camera path

Tap Create → Create from Image → Camera → capture → allow the on-device analysis to complete. The captured JPEG enters the same decoder and generation path as Photos Library and file import. Canceling the camera returns to the generator without changing the previous result.

## Benchmark record

For each real fixture record: expected subject, actual Vision concepts and returned confidence values, selected concept, whether correction was required, recognition duration, layout, structural validation, solver status and action count when verified, total generation duration, visual fidelity notes, and fallback behavior. These values must come from a real run; mocked tests are not benchmark results.

## Known caveat

Recognition and solvability are independent. A recognizable procedural candidate can still be unsolved. Keep the warning visible, regenerate or edit it, and never describe a generic fallback as a faithful recreation.
