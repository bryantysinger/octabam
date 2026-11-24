REC MATRIX adds **MTRX** to a recorder's SRC3 list. A recorder set to MTRX
records a mix of any sources you choose: the inputs A, B, C and D, the
pairs AB and CD, tracks T1 to T8, MAIN and CUE. Each of the eight recorders
has its own mix, chosen on a full-screen matrix and edited on the trig
keys, and the matrix is saved with the project.

Stock gives a recorder INAB, INCD and one SRC3 source. MTRX fills the SRC3
slot with as many sources as you like, so a buffer can take, say, three
tracks and the cue bus at once, without falling back to MAIN and taking
everything. It is built for resampling chains and sound-on-sound looping,
and for switching what a buffer hears during a performance: changes made
while recording fade in and out instead of clicking, and can be timed to
the beat.

## Access

REC MATRIX needs BRAIN in the same image: the matrix is saved in BRAIN's
project settings. It is not in an official remix; build the test remix
`rec-matrix`, or add the module to your own remix.

A project saved with MTRX still opens on a stock Octatrack. A recorder set
to MTRX shows SRC3 = CUE there.

## Quick start

1. **Set a recorder to MTRX.** Select the track, hold **FUNC** and press
   **REC AB** to open RECORDING SETUP 1. Turn **SRC3** (knob E) past CUE to
   **MTRX**.
2. **Open the matrix.** Hold **CUE** and press **MIX**, from any page. (On
   RECORDING SETUP 1 with SRC3 on MTRX, pushing **knob E** opens it too.)
3. **Choose the sources.** The trig keys turn the active track's sources on
   and off; selected sources light orange. Trigs 1 to 8 are T1 to T8, 9 is
   AB, 10 is CD, 11 to 14 are A to D, 15 is MAIN and 16 is CUE.
4. **Close it** with **NO**, **CUE + MIX** or **knob E**. Every change is
   saved with the project as you make it; there is nothing to confirm.
5. **Record** as you would on stock: a recorder trig, or the REC keys. The
   recorder's own settings (INAB, INCD, RLEN, TRIG, LOOP, FIN and FOUT)
   work as usual.

A recorder set to MTRX whose row is empty records silence. A new project
starts with every row empty.

## The matrix

The screen shows all eight recorders at once, one row each, with a column
per source. The columns follow the trigs: 1 to 8 for the tracks, then AB,
CD, A, B, C, D, M (MAIN) and Q (CUE). A filled box is a selected source; a
dot is one that isn't.

The active track's row has its number at the left and a pointer at the
right. The title reads **REC BUF** and the recorder's number, followed by
the same stop, play or record icon stock shows on the track's tab.

The matrix opens for whatever track is active, whether its SRC3 is MTRX or
not, so you can set up a row before switching the recorder over.

## Keys in the matrix

| key | what it does |
|---|---|
| **trigs 1 to 16** | turn the active row's sources on and off |
| **track keys** | make that track's row active |
| **UP / DOWN** | step the active row toward T1 / toward T8, stopping at the ends |
| **LEFT / RIGHT** | show QUANT; while it is showing, step it (below) |
| **SRC, AMP, LFO, FX1, FX2** | close the matrix and go to that page |
| **NO**, **CUE + MIX**, **knob E** | close the matrix and return to the page it was opened from |

The six knobs do nothing while the matrix is open.

With the record button lit (grid recording), the trigs place recorder trigs
as on stock everywhere except inside the matrix. While the matrix is open
they edit it.

## The track keys

While the matrix is open, the track keys show what each buffer is doing:

| colour | the buffer |
|---|---|
| green | playing |
| red | recording |
| amber | recording and playing |
| off | stopped |

The active track is bright and the others dim. If the active track is
stopped, its key glows dimly so you can still see which row you are on.

A track muted with **FUNC + track** flashes its colour, lit for one beat and
dark the next, while its buffer plays or records. With the sequencer
stopped the flash holds.

As on stock, the REC keys don't start a take while the record button is
lit, so a REC press then leaves the key and the title's icon as they were.

## Mixing

MTRX mixes by stock's own rules, so a source sounds the same in MTRX as it
does through INAB, INCD or a stock SRC3 setting.

- Every source enters at full level, with no gain per source. The mix is
  summed and clipped once, at 24 bits.
- **AB** records A on the left and B on the right. **A** or **B** alone
  records that input on both sides. **A and B** together, without AB, fold
  to mono at half level each, as stock's A+B does. The same holds for CD,
  C and D.
- A pair and its own inputs can't be selected together: turning AB on turns
  A and B off, and turning A or B on turns AB off. The newest press wins.
- **T1 to T8** are taken where stock's SRC3 takes them: after FX2, before
  the track's level. **MAIN** and **CUE** are stock's MAIN and CUE.
- INAB and INCD in RECORDING SETUP still add their inputs on top of the
  matrix. If a row already has AB, leave INAB off, or A and B are recorded
  twice.

Since there is no level compensation, a row with many loud sources can
clip. Turn sources down at their tracks, or send them to CUE and record CUE
instead, when you need headroom.

## Changing the mix while recording

A change to a row during a take fades each source in or out over 1.5 ms,
so you can switch sources while recording without clicks. Moving between
an input and its pair crossfades too: going from A alone to AB keeps A on
the left and crossfades the right side from A to B.

A take always starts with the row as it stands, at full level, however the
row changed between takes.

### QUANT

QUANT decides when a change takes over while the sequencer plays. Press
**LEFT** or **RIGHT** once in the matrix to show the setting; while it is
showing, LEFT and RIGHT step through it:

| QUANT | a change takes over |
|---|---|
| **OFF** | at once (the default) |
| **1/2 TRIG** | on the next half-trig of the pattern's grid |
| **1 TRIG** | on the next trig |
| **2, 3, 4 TRIGS** | on the 2nd, 3rd or 4th trig after the change |

The count starts from the change, not from the bar: QUANT 3 means three
trigs later, wherever that falls, crossing into the next bar if need be.
The fade finishes on the trig itself, so a note that starts there is
recorded whole.

The matrix and its trig keys show your edit at once; the recording follows
on the trig. Further edits before then go along with it. With the sequencer
stopped, and at the start of a take, a change takes over at once whatever
QUANT says. QUANT is one setting for all eight recorders, saved with the
project.

## Saving

The matrix and QUANT are saved with the project as you edit them; SAVE
PROJECT is not needed for them. They are one set for the whole project,
shared by every Part. Whether a recorder uses MTRX is its SRC3 setting,
which belongs to the Part as on stock.

The rows also appear in **BRAIN > SETTINGS** as REC1 to REC8, one number
per recorder, along with QUANT. The number is the row in a coded form and
reads negative when CUE is selected; the matrix is the place to edit rows.

## Typical routings

A row is written below as the sources it selects: **R1: T1 + AB** means
recorder 1's row has T1 and AB turned on (trigs 1 and 9). In each case the
recorder's SRC3 is MTRX, and INAB and INCD are off unless stated.

### Sound-on-sound looping

**One loop.** T1 is a FLEX track playing recorder 1's buffer, with a
recorder trig and a playback trig on step 1 and RLEN as long as the loop.

- **R1: T1 + AB.** Each pass records the loop as it plays, plus your
  input: overdubbing, the same as stock's SRC3 = T1 with INAB = AB. How
  much of the old loop survives each pass is set by the track's level
  settings, as on stock.
- A mono instrument on A alone: **R1: T1 + A** records it on both sides.
  Two mono sources on A and B that you want centred: **R1: T1 + A + B**
  folds them to mono.

**Two loopers.** A guitar on AB and a synth on CD, each with its own loop:

- **R1: T1 + AB** and **R2: T2 + CD**. T1 and T2 are FLEX tracks on
  their own buffers. Each loop hears only its own instrument.
- To let one bleed into the other, add the other track: **R2: T2 + T1 +
  CD** prints the guitar loop into the synth loop on every pass.

**Overdub or replace, on the trigs.** In a looping row, the track's own
trig decides whether the old loop is kept:

- **R1: T1 + AB** overdubs.
- **R1: AB** replaces: the pass records the input alone, writing over
  the loop.

With the matrix open during a take, press trig 1 to switch between the two.
The switch fades, so it doesn't click, and with QUANT set it lands on the
beat: punch in a fresh bar, then press trig 1 again to go back to layering.

**A chain of loops.** Each track records the one before it, so a phrase
moves down the tracks pass by pass, in the manner of a tape delay with
several heads:

- **R2: T1**, **R3: T2**, **R4: T3**, and so on, each track playing its
  own buffer.
- Add an input to any row (**R3: T2 + AB**) to play into the chain at
  that point, or close the loop with **R1: T7 + AB** so the last track
  feeds the first.

### Submixes to a buffer

Track sources are taken after FX2 and before the track's level, as stock's
SRC3 takes them, so a submix keeps each track's effects and ignores where
its level knob or the crossfader sit.

- **A drum stem.** Drums on T5 to T8: **R8: T5 + T6 + T7 + T8**. Record
  one pattern length to get the drums as one sample, effects included,
  for chopping or slicing later.
- **Everything but one track.** To resample the pattern while replacing
  T1, select every other track: **R1: T2 + T3 + ... + T8**. MAIN would
  take T1 too, and the inputs heard through the mixer.
- **Tracks without the inputs.** MAIN includes whatever the mixer's DIR
  settings send from the inputs. Selecting the tracks one by one gives the
  mix without them.
- **An instrument with its effect, plus the dry signal.** A THRU track on
  T3 playing AB through FX1 and FX2: **R3: T3 + AB** records the
  processed and the dry signal together, as a parallel blend.
- **CUE as a bus.** Send tracks to CUE (CUE + track) and record **CUE**:
  which tracks are in the submix is then set on the cue keys while you
  play, and the row stays the same. **CUE + AB** adds your input to it.

Each source enters at full level, so a submix of several loud tracks can
clip. Bring the tracks down at their AMP or sample settings, or use CUE
and the cue level, when a submix needs headroom.

### Performance

With the matrix open, the sixteen trigs work as a switchboard for what each
buffer hears. A few ways to use it while the sequencer runs:

- **Switch instruments into a loop.** **R1: T1 + AB** for the guitar
  verse, then swap AB for CD on the beat to layer the synth into the same
  loop. With QUANT at 1 TRIG or more the change lands on the grid.
- **Capture a moment.** Turn MAIN on for a bar in a row that is recording
  to drop the whole mix into the loop, then turn it off again.
- **Play over a loop without adding to it.** In a sound-on-sound row,
  turn the input off (**R1: T1**): the loop keeps recording itself, at
  the level the track gives it each pass, with nothing added while you
  play live over it. Turn the input back on, on the beat, to layer again,
  with no need to re-arm the recorder.
- **Move between rows quickly.** Track keys or UP and DOWN change which
  row the trigs edit, and the track keys show which buffers are recording
  (red) and playing (green), so you can see where an edit will land.
- **Prepare the next routing.** A row can be edited while its track's
  SRC3 is still something else. Set it up, then switch SRC3 to MTRX when
  you want it.

QUANT is shared by all recorders. Set it once for the set you are playing:
OFF for hand-timed changes, 1/2 or 1 TRIG for edits that land on the beat,
2 to 4 TRIGS to press a change early and have it arrive later.
