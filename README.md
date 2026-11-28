# ReaNvelopes

Envelope generators for REAPER. Make a curve, then send it where it is needed:

- a **parameter envelope** (as an automation item on the selected lane),
- a **MIDI CC, pitch bend or channel pressure** lane in a MIDI item,
- the **velocity, length, pitch or channel of the notes** of a MIDI item,
- the **ReaCat** catalogue of curves, to be used by other tools.

Three generators: **RAND** (random shapes), **OSC** (a polygon LFO) and **DRAW** (draw a curve freehand or by points, stamp waves, copy and paste, transform; the panel is sailok's). Everything is edited afterwards in REAPER itself. Settings can be saved as presets.

Needs ReaImGui, the SWS extension and js_ReaScriptAPI (all via ReaPack). Copy the folder into REAPER's Scripts folder and load `ReaNvelopes.lua` into the Actions list. The manual is in `doc/`.

## Part of Michaela

ReaNvelopes is one part of **Michaela**, tjingboem's system for composing electroacoustic music in REAPER. It works fully on its own. Together with **ReaSnap**, the part of Michaela that remembers, it does something REAPER cannot do by itself: the settings of a curve are stored on the item or automation item that was written, and come back in the window later. The other parts of Michaela generate and reshape MIDI (ReaAC, ReaMaskM, ReaGestM, ReaShapeM) and make sound (ReaSamp, Scanned, SpectralTransfer). If ReaNvelopes is useful to you, a small donation for the other scripts is welcome.

## Credits and licence

ReaNvelopes is free software under the MIT licence (`LICENSE`). Parts of the code are from sailok's ReaCurve (https://github.com/sailok-audio/ReaCurve, MIT licence, see `LICENSE_ReaCurve.txt`), used with his permission. The DRAW panel is his.
