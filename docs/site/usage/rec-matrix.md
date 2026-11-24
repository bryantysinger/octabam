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

## Examples

**Sound on sound with your own mix.** T1 is a FLEX track on recorder 1,
looping. Recorder 1's row: T1 and AB. Each pass records the loop and your
input together, the same as stock's SRC3 = T1 with INAB = AB. Add T5 to the
row to fold a drum track into the loop as well, or CUE to fold in whatever
you send to CUE.

**A resampling chain.** T2 records T1, T3 records T2, and so on: rows 2 to
8 each select the previous track. Each buffer can add its own extras, such
as an input or CUE, to what the track before it holds.

**Switching sources live.** Set QUANT to 1 TRIG, open the matrix during a
long take and move a row from AB to CD on the beat to switch instruments,
or turn MAIN on for a bar to capture the whole mix.
