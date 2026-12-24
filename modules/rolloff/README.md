# `rolloff` -- ROLLOFF

A highpass and a lowpass with no resonance that never add gain. An ordinary
filter as it comes; made for a track that records itself.

In sound on sound a filter is applied again on every pass, so an ordinary one
keeps closing: a 6 dB/oct lowpass at 4 kHz is at 1.2 kHz after 8 passes and
600 Hz after 32, and the least gain above unity grows without end. ROLLOFF
sets **how much a pass may remove**, never adds gain, and is the input bit for
bit when it is off.

FX1 or FX2, no buffer.

## Knobs

| page | slot | name | range (default) | what it does | FUNC stops |
|---|---|---|---|---|---|
| 1 | A | LP | 13 Hz–18.9 kHz, OFF (OFF) | lowpass corner, a semitone a step. With LINK it is **WDTH**, the distance above HP in octaves | octaves 19.5 Hz–10 kHz, OFF; whole octaves with LINK |
| 1 | B | LDEP | 0–24 dB, FULL (FULL) | the most LP removes in a pass | 0 0.1 0.25 0.5 1 2 3 6 12 24 dB, FULL |
| 1 | C | LSLP | 6DB, 12DB | LP slope, an octave | |
| 1 | D | HP | OFF, 13.8 Hz–20 kHz (OFF) | highpass corner, the same scale | OFF, the same octaves, 20 kHz |
| 1 | E | HDEP | 0–24 dB, FULL (FULL) | the most HP removes in a pass | as LDEP |
| 1 | F | HSLP | 6DB, 12DB | HP slope, an octave | |
| 2 | A | LINK | OFF, ON | HP moves both corners; LP is the distance between them | |

The corners are −3 dB at the value they print, at either slope (depths FULL).
A new instance does nothing until a corner is turned. HDEP and LDEP at FULL
make an ordinary HP and LP; in a loop, turn them down (1 dB is slow and
tape-like).

A slope can be changed, locked or modulated while playing: the corner carries
on from where it was, no rougher than a lock of the corner itself.

The panel prints a value while its knob turns. The LP knob's name follows LINK
when LP or LINK is turned; the name is shared by every track running the
effect, so after a move to a track with the other LINK it is right from the
next turn.

## Why it can't make a loop grow

- **Still.** Each section is x − m·(what it removes), 0 ≤ m ≤ 1, of a one-pole:
  no frequency is above unity. HP removes a trapezoidal lowpass, which is zero
  at Nyquist, so the top end isn't shaved a little every pass.
- **Moving.** A corner or depth that moves can release energy the section has
  stored; an LFO locked to the loop could pump a loop with it (without the
  measure below, up to 1.8× a pass in a search over very short loops). A
  section's stored energy is W·s², W = m(1 − b)/b. Whenever W would rise, the
  state is scaled down by at least enough to pay for it, so buffer energy plus
  stored energy never rises, whatever the modulation. With the knobs still the
  scale is exactly 1.
- **Rounding** is to nearest. A truncation would add a DC of up to an LSB a
  pass, or eat quiet tails. The HP's state is 48 bits: with 24 a 13 Hz corner
  would leave DC about 84 dB down.

Within a loop the level can still build from what is played into it.

## Cost

The cycle model (`interlock_scan.py`, not a unit), a 16-sample block:

| setting | cycles a sample | of a core |
|---|---|---|
| off | 16 | 0.3 % |
| HP or LP at 6DB | 49, 46 | 1.1 %, 1.0 % |
| HP and LP at 6DB | 79 | 1.7 % |
| one at 12DB, one at 6DB | 109 to 113 | 2.4 to 2.5 % |
| both at 12DB | 142 | 3.1 % |
| 6DB, one corner moving every block | 112 | 2.5 % |
| 6DB, LINK, both corners moving | 119 | 2.6 % |
| 12DB, LINK, both corners moving | 188 | 4.2 % |
| 12DB, both corners and both depths moving | 277 | 6.1 % |

Stock FILTER is 236 (5.2 %) in the same model. The targets are worked out only
when a knob, an LFO or a lock moves a word.

591 words of code, in PLATE REV's 594, and a 198-word table in its X data.

## Files

`rolloff_ref.py` the integer reference and the table's source;
`rolloff.dsp` the Faust listening model (`tools/verify/rolloff_faust.py`
nulls it against the DSP: -104 dBFS or better held still, -80 while things move); `readouts.s` the values as Hz,
octaves and dB; `func_stops.s` the FUNC stops. Gates:
`verify_rolloff.py` (bit-identical to the reference, the labels, the
loop), `verify_rolloff_knobs.py` (the stops and every readout).

Not yet run on a unit. Every instruction form it uses has run on one in
another module.
