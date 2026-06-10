# polyphase

granular phasing for [monome norns](https://monome.org/norns)

four granular voices play back the same sample at subtly different speeds. the drift between them generates slowly evolving, overlapping phase patterns — steve reich's tape phasing technique, granulated.

built on the [glut](https://github.com/artfwo/glut) engine by @artfwo. because glut decouples grain *speed* from *pitch*, the voices drift in position against one another without any change in pitch.

voices 5–7 of the engine are intentionally left free, reserved for a future record/dub layer.

---

## requirements

- norns
- the **glut** engine, installed separately:
  ```
  ;install https://github.com/artfwo/glut
  ```
- a sample to load
- optional: monome grid (128)
- optional: 16-fader midi controller

---

## installation

install glut first (see above), then:

```
;install https://github.com/groundforms/polyphase
```

or clone into `~/dust/code/polyphase/`.

---

## getting started

1. open polyphase
2. **params > select sample** and load an audio file
3. press **k3** to gate all four voices on
4. the voices begin phasing against each other automatically

each voice starts with a small built-in speed offset, so the phasing emerges on its own. nudge the drift further with enc2 or the midi faders to taste.

---

## screen

four horizontal bars, one per voice. the dim filled portion shows how far through the sample each grain position has travelled; the bright vertical line is the playhead. the selected voice is outlined. the title sits lowercase, top right.

```
                                        polyphase
 ▒▒▒▒▒▒▒▒▒▒▒│                               v1
 ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒│                         v2
 ▒▒▒▒▒│                                      v3
 ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒│                   v4
```

---

## norns controls

| control | function |
|---------|----------|
| enc1 | select voice |
| enc2 | selected voice drift (fine) |
| enc3 | selected voice level |
| key2 | resync all voices to start |
| key3 | gate all voices on / off |

---

## grid (optional)

```
row 1:  [play all] [stop all] [resync] . . . . . . . . . . .
row 2:  [gate] [════════ phase bar ═══════════════════════]  v1
row 3:  [gate] [════════ phase bar ═══════════════════════]  v2
row 4:  [gate] [════════ phase bar ═══════════════════════]  v3
row 5:  [gate] [════════ phase bar ═══════════════════════]  v4
```

- **row 1:** play all · stop all · resync all to start
- **rows 2–5, col 1:** toggle that voice's gate
- **rows 2–5, cols 3–16:** press anywhere on the bar to seek that voice to that position

---

## midi control

### 16n faderbank (auto-detected)

if a [16n faderbank](https://github.com/16n-faderbank/16n) is connected at launch, polyphase binds to it automatically (it transmits cc 32–47 by default and enumerates as "16n"). auto-binding can be turned off in **params > control > auto bind 16n**.

| fader | function |
|-------|----------|
| 1–4   | voice 1–4 drift (bipolar — centre = parity) |
| 5–8   | voice 1–4 level |
| 9–14  | unassigned (free for the future dub layer) |
| 15    | master speed |
| 16    | reverb mix |

### any other controller

with the 16n auto-bind off, or any other controller connected, a fixed **cc 1–8** block applies:

| cc | function |
|----|----------|
| 1–4 | voice 1–4 drift (bipolar: 63/64 = parity) |
| 5–8 | voice 1–4 level |

master speed and reverb stay on the params menu / encoders for generic controllers. set your controller's first eight faders to cc 1–8, or use the norns midi map (params) for any other layout.

**drift is bipolar** in both layouts:
- centre (cc 63/64) = parity with master speed (no drift)
- above centre = faster, up to +4×
- below centre = slower / reverse, down to −4×

keep the drift faders near centre for slow, classic reich-style phasing. push them out for granular chaos.

---

## params

**main**
- select sample
- master speed

**control**
- auto bind 16n (yes / no)

**grain** (global — shared across all four voices)
- grain size (0.01–0.5s)
- density (1–256 hz)
- jitter (position randomisation)
- spread (stereo pan randomisation)
- pitch (−2 to +2, independent of speed)

**reverb** (glut's built-in)
- mix · room · damp

**per voice (1–4)**
- drift · level · pan

---

## tips

**classic phasing**
leave the drift faders near centre. the tiny built-in speed offsets pull the voices slowly apart and back together over minutes. raise the grain size and lower density for a smoother, more sustained texture.

**granular clouds**
small grain size (~0.02s) with high density (100hz+) and some jitter turns the sample into a diffuse cloud. add spread for width.

**pitch vs speed**
because glut separates the two, you can set a global pitch shift while the voices still phase by speed — or push individual voice drift hard into reverse without the pitch dropping.

---

## roadmap

- voices 5–7 reserved for a softcut-based record / dub layer (frippatronics-style self-recording with offset feedback)

---

## credits

- granular engine: [glut](https://github.com/artfwo/glut) by @artfwo
- original two-voice reich phasing script by [asymmetriccut](https://github.com/asymmetriccut/reich-phase)

---

## license

mit
