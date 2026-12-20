"""_bt_mtrx_daily -- _bt_daily plus REC MATRIX, on main merged with rec-matrix.

octabam core + REC MATRIX + REC CS1 SKIP, USB 4 in (ABCD) / 4 out (MAIN CUE),
SCREEN, LOAD METER, FRAME GUARD, REMOTE. Effects: VIBRATO, TREMOLO, LOFI2, TUNED COMB,
EQUALIZER, PHASER on FX1; all of them plus DELAY and DARK REV on FX2.
"""

from remix.schema import Pin, Remix

CORE = ("XF CURVE", "BRAIN", "STORE", "KITS", "MIDI SCENES", "SCENES P2", "PLOCKS P2",
        "CC MAP", "CC FEEDBACK", "EVENTS", "USB",
        "RECORDER LOOP FIX", "BATCH_BUGFIXES", "ERASE_EMPTY_TRIGLESS_LOCKS",
        "QUANTIZE_LIVE_REC_TOGGLE", "REC_TRIG_MUTE", "MUTE_MODES",
        "SCALE QUANTIZER", "TUNER", "DIRECT_JUMP_KYOTI", "RELOAD_FROM_PROJECT", "RLEN PLEN",
        "ATA WRITE GUARD",
        "LOAD METER", "FRAME GUARD", "DELAY REST", "REMOTE")
FX1 = ("VIBRATO", "TREMOLO", "LOFI2", "TUNED COMB", "EQUALIZER", "PHASER")
FX2_ONLY = ("DELAY", "DARK REV")

REMIX = Remix(
    name="_bt_mtrx_daily",
    family="mods",
    doc="_bt_daily plus REC MATRIX; effects VIBRATO, TREMOLO, LOFI2, TUNED COMB, EQUALIZER, PHASER, DELAY, DARK REV.",
    modules=CORE + ("REC MATRIX", "REC CS1 SKIP", "SCREEN") + FX1 + FX2_ONLY,
    fx1=FX1,
    fallback="NONE",
    settings={("octabam.usb", "TRACKS"): "OFF", ("octabam.usb", "MAIN"): 1,
              ("octabam.usb", "CUE"): 1, ("octabam.usb", "MASTER"): 0,
              ("octabam.usb", "IN"): "ABCD",
              ("kyoti.mute-modes", "PLACE"): Pin("DRAM"),
              ("octabam.vibrato", "SLOTS"): Pin("FX1+FX2"),
              ("octabam.tuned-comb", "SLOTS"): Pin("FX1+FX2")},
)
