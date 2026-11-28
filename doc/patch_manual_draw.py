#!/usr/bin/env python3
"""28 Nov 2026: the manual for the new DRAW (sailok's panel inside ReaNvelopes), the Michaela paragraph and the MIT licence.
Edits ReaNvelopes_Manual.odt in place (a backup <file>.bak-draw is made once). Run from the doc folder: python3 patch_manual_draw.py"""
import re, sys
from xml.sax.saxutils import escape
from odt_edit import Odt, plain

o = Odt("ReaNvelopes_Manual.odt", "2026-11-28-draw")

def inline(t):
    return re.sub(r"\*\*(.+?)\*\*", r'<text:span text:style-name="B">\1</text:span>', escape(t))
def H1(t):   return '<text:h text:style-name="H1" text:outline-level="1">%s</text:h>' % escape(t)
def H2(t):   return '<text:h text:style-name="H2" text:outline-level="2">%s</text:h>' % escape(t)
def BODY(t): return '<text:p text:style-name="Body">%s</text:p>' % inline(t)
def NOTE(t): return '<text:p text:style-name="Note">%s</text:p>' % inline(t)
def BUL(items):
    return '<text:list text:style-name="LBul">' + ''.join(
        '<text:list-item><text:p text:style-name="ListText">%s</text:p></text:list-item>' % inline(x) for x in items) + '</text:list>'
_tn = [0]
def TABLE(head, rows):
    _tn[0] += 1
    t = '<table:table table:name="TblDraw%d" table:style-name="Tbl16"><table:table-column table:style-name="Tbl16.C0"/><table:table-column table:style-name="Tbl16.C1"/><table:table-column table:style-name="Tbl16.C2"/>' % _tn[0]
    t += '<table:table-header-rows><table:table-row>' + ''.join(
        '<table:table-cell table:style-name="CellH" office:value-type="string"><text:p text:style-name="TableHead">%s</text:p></table:table-cell>' % escape(h) for h in head) + '</table:table-row></table:table-header-rows>'
    for r in rows:
        t += '<table:table-row>'
        for j, c in enumerate(r):
            t += '<table:table-cell table:style-name="Cell" office:value-type="string"><text:p text:style-name="%s">%s</text:p></table:table-cell>' % ("TableFirst" if j == 0 else "TableText", inline(c))
        t += '</table:table-row>'
    return t + '</table:table>'

# ---------------------------------------------------------------- chapter 9
chapter = (
  H1("9. DRAW: draw a shape") +
  BODY("DRAW is a canvas with a full set of tools for drawing and editing a curve. The panel in the middle of the DRAW tab is the DRAW tool of sailok's ReaCurve, used with his permission and under his MIT licence. ReaNvelopes puts its own PRESETS bar and the Flip X and Flip Y buttons above it, and its own OUTPUT section below it, so that DRAW is used like RAND and OSC. The **?** button at the top of the panel lists every mouse gesture and shortcut.") +
  H2("9.1 The curve") +
  BODY("The curve is a list of points with a segment between every two points. Each segment has its own line shape. The first point sits on the left edge and the last on the right edge. A new DRAW starts with two points in the middle, a flat line. A point can also be a **jump**: the curve arrives at one level and leaves at another at the same moment, a vertical line.") +
  H2("9.2 The three tools") +
  TABLE(["Tool", "Key", "What it does"], [
    ["Select", "S", "The base tool. Click or drag points and segments. Drag on empty space for a rectangle selection (Shift adds to it). Double-click adds a point. Right-click deletes a point. Drag the yellow diamond to curve the selected segments."],
    ["Draw", "D, or hold Ctrl", "Drag to paint the curve freehand. Going back over the stroke paints it again: the last pass wins."],
    ["Pattern", "P, or hold Ctrl+Shift", "Stamps a wave (see 9.3). Click or drag to stamp, double-click to stamp over the whole curve, the mouse wheel sets the number of cycles."],
  ]) +
  BODY("**Snap** (key G) makes points and stamps follow the grid. Grid X and Grid Y set the number of columns (1 to 64) and rows (1 to 32). **Esc**, or a click on empty space, brings back the Select tool.") +
  H2("9.3 Stamping waves") +
  BODY("The block INSERT PATTERN has ten waves: Sine, Triangle, Square, Saw up, Saw down, Pump (a sidechain pump: fast drop, slow recovery), Stairs (four rising steps in each cycle), Trapezoid, Half sine (arches from the bottom) and Damped (a sine that fades out). Choose a wave, then stamp it with the Pattern tool.") +
  BUL(["**Cycles** (1 to 64) is the number of waves in the stamp.",
       "**Stretch over range** puts the cycles over the stamped range. **Repeat per column** puts that number of cycles in every grid column of the range. Key R switches between the two, and holding Alt uses the other one for a single stamp."]) +
  H2("9.4 Editing the curve") +
  BUL(["**Select, copy and paste.** Ctrl+C copies and Ctrl+X cuts the selected stretch. Ctrl+V arms the paste: click to drop the copy, drag to fit copies into a range, double-click to fill the whole curve, and the mouse wheel sets the number of copies. Ctrl+D duplicates the selection after itself. Del deletes the selected points.",
       "**Undo and redo.** Ctrl+Z undoes, Ctrl+Shift+Z or Ctrl+Y redoes. The two buttons in the top row do the same. **Clear drawing** (red) starts again with the flat line, and it can be undone too.",
       "**Transform selection.** The knobs Amplitude, Offset and Phase work on the selected points and segments, or on the whole curve when nothing is selected. A negative Amplitude turns the selection upside down. Reset puts them back.",
       "**Segment shape.** The row of buttons sets the line shape of the selected segments: Linear, Step (holds the value, then jumps), S-curve (slow start and end), Ease out (fast start), Ease in (fast end) and Bezier, a curve with a Tension slider. The button Random gives every selected segment a random bend."]) +
  H2("9.5 Load from REAPER") +
  BODY("**Load from REAPER** takes automation that already exists into the canvas, to be edited and written back. It reads the first of these that it finds: a selected automation item, two or more selected envelope points, or the time selection on the selected envelope. The button shows what it would take, or what you need to select.") +
  H2("9.6 Flip X and Flip Y") +
  BODY("These two buttons are ReaNvelopes' own and sit above the panel. **Flip X** reverses the curve in time, so that it runs backwards, with the heights kept. **Flip Y** turns it upside down, with the times kept. Each acts once, and clicking it twice gives the shape back. They can be undone. In a Step segment Flip X is only approximate, because a step holds the value of the point on its left.") +
  H2("9.7 Presets") +
  BODY("Save drawings that you want to use again with Save. They go into the folder DRAWPresets. A preset keeps the curve, with its jumps and the line shape of every segment, and the settings Snap, Grid X, Grid Y and Cycles. Loading a preset can be undone. Presets that were made with the first DRAW of ReaNvelopes still load: their one mode for the whole curve (Linear, Smooth or Step) becomes straight, S-curve or step segments.") +
  H2("9.8 What is different from before") +
  BODY("The first DRAW of ReaNvelopes had a Shape mode (Linear, Smooth or Step for the whole curve) and a Resolution setting. Both are gone: every segment has its own shape now, and a freehand stroke simplifies itself. The OUTPUT section works as before.")
)
a = o.xml.index('<text:h text:style-name="H1" text:outline-level="1">9. DRAW: draw a shape</text:h>')
b = o.xml.index('<text:h text:style-name="H1" text:outline-level="1">10. Working with the result in REAPER</text:h>')
o.xml = o.xml[:a] + chapter + o.xml[b:]
o.log.append("chapter 9 replaced")

# the table of contents lines of chapter 9
toc_old = ''.join('<text:p text:style-name="Toc2">%s</text:p>' % t for t in ["9.1 Drawing", "9.2 Shape mode", "9.3 Resolution", "9.4 Presets"])
toc_new = ''.join('<text:p text:style-name="Toc2">%s</text:p>' % t for t in [
    "9.1 The curve", "9.2 The three tools", "9.3 Stamping waves", "9.4 Editing the curve", "9.5 Load from REAPER", "9.6 Flip X and Flip Y", "9.7 Presets", "9.8 What is different from before"])
o.replace(toc_old, toc_new)

# chapter 1: the table row of DRAW, and where ReaNvelopes belongs
o.rewrite("A shape that you draw by hand with the mouse", inline("A canvas for drawing a curve freehand or by points, stamping waves, copying and pasting, and bending every segment. The panel is sailok's."))
o.rewrite("A specific gesture that you have in mind", inline("A specific gesture that you have in mind: a swell, a fall, a staircase, a drawn wave."))
o.insert_after("Nothing is written to your project until you press the write button",
  BODY("ReaNvelopes is one part of **Michaela**, tjingboem's system for composing electroacoustic music in REAPER. It works fully on its own. Together with ReaSnap, the part of Michaela that remembers, it does something that REAPER cannot do by itself: the settings of a curve are stored on the item or automation item that was written, and come back in the window later (section 3.4). The other parts of Michaela generate and reshape MIDI (ReaAC, ReaMaskM, ReaGestM, ReaShapeM) and make sound (ReaSamp, Scanned, SpectralTransfer). If ReaNvelopes is useful to you, a small donation for the other scripts is welcome."))

# quick start 4.3: the default tool is Select
o.rewrite("Open DRAW. Draw a rising line across the canvas", inline("Open DRAW. Press D to choose the Draw tool, or hold Ctrl, and drag a rising line across the canvas with the mouse."))

# reference table: the settings of DRAW
old_rows = (
  '<table:table-row><table:table-cell table:style-name="Cell" office:value-type="string"><text:p text:style-name="TableFirst">Shape mode</text:p></table:table-cell><table:table-cell table:style-name="Cell" office:value-type="string"><text:p text:style-name="TableText">Linear, Smooth, Step</text:p></table:table-cell><table:table-cell table:style-name="Cell" office:value-type="string"><text:p text:style-name="TableText">Linear</text:p></table:table-cell></table:table-row>'
  '<table:table-row><table:table-cell table:style-name="Cell" office:value-type="string"><text:p text:style-name="TableFirst">Resolution</text:p></table:table-cell><table:table-cell table:style-name="Cell" office:value-type="string"><text:p text:style-name="TableText">2 to 32</text:p></table:table-cell><table:table-cell table:style-name="Cell" office:value-type="string"><text:p text:style-name="TableText">8</text:p></table:table-cell></table:table-row>')
def row(a, b, c):
    return ('<table:table-row><table:table-cell table:style-name="Cell" office:value-type="string"><text:p text:style-name="TableFirst">%s</text:p></table:table-cell>'
            '<table:table-cell table:style-name="Cell" office:value-type="string"><text:p text:style-name="TableText">%s</text:p></table:table-cell>'
            '<table:table-cell table:style-name="Cell" office:value-type="string"><text:p text:style-name="TableText">%s</text:p></table:table-cell></table:table-row>') % (escape(a), escape(b), escape(c))
new_rows = row("Snap", "On, off (key G)", "Off") + row("Grid X", "1 to 64", "8") + row("Grid Y", "1 to 32", "4") + \
           row("Cycles", "1 to 64", "1") + row("Distribution", "Stretch over range, Repeat per column", "Stretch over range") + \
           row("Segment shape", "Linear, Step, S-curve, Ease out, Ease in, Bezier", "Linear") + row("Tension (Bezier)", "-1 to +1", "0")
o.replace(old_rows, new_rows)

# credits and licence
o.rewrite("ReaNvelopes is written by tjingboem productions.", inline("ReaNvelopes is written by tjingboem productions. The DRAW panel, and the envelope tools on which RAND and OSC are based, are from ReaCurve by sailok (https://github.com/sailok-audio/ReaCurve), used with his permission and under his MIT licence; his licence text is in the file LICENSE_ReaCurve.txt in the ReaNvelopes folder. ReaNvelopes uses ReaImGui, the SWS Extension and js_ReaScriptAPI, which have their own licences and are not part of ReaNvelopes."))
o.rewrite("This version has a placeholder licence", inline("ReaNvelopes is free software under the MIT licence (the file LICENSE in the ReaNvelopes folder): you may use, copy, change and share it, as long as the licence texts stay with it."))
o.save()
print("\n".join(o.log))
