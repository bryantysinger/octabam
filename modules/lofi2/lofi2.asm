; ---------------------------------------------------------------------------
; LOFI2 -- one modulator, then sample-rate and bit reduction.
;
; Ring mod OR stereo frequency shifter, then SRR and BRR, then a high-shelf
; cut. All three are our own code, measured against stock LO-FI where it has
; the same control. The chain is
;   dry -> modulator -> MIX -> SRR -> BRR -> LPF -> out:
; the hold and the crush see the MODULATED signal, so the reduction aliases
; the ring output rather than the dry. MIX is the MODULATOR's depth and sits
; before the reduction pair, so SRR and BRR are live at MIX=0 -- see the MIX
; block below.
;
; All three MODE positions are implemented: 0 runs the ring block, 1 and 2 run
; the shifter, DOWN with the carrier running backwards. The two modulators are mutually
; exclusive and each is skipped by a forward branch.
;
; Same contract as ripple_svf.asm / warp_fold.asm / character.asm: a per-track
; INSERT reading x:(r0) / x:(r0+n0) and writing back in place, n7 frames, no
; bus, no absolute Y, all state in this instance's r7 block.
;
; ---- knobs ----------------------------------------------------------------
;   p0 FREQ   carrier frequency, EXPONENTIAL, six octaves from RANGE's base
;   p1 MIX    modulator depth only: crossfades ring/shift against dry.
;             SRR and BRR run after it and are LIVE AT MIX=0.
;   p2 FDBK   SHIFT: feedback, the f/f+d/f+2d ladder
;        GAIN   RING: makeup gain on the ring product, 2^(k/64): 0 dB at 0,
;             +6 dB at 64, +11.9 dB at 127 (the panel renames the slot per
;             MODE; one knob word, read per mode)
;   p3 SRR    sample-rate reduction, a fractional hold at stock LO-FI's
;             measured rates: 44,100 Hz at 0 down to 3,564 Hz at 127
;   p4 BRR    bit depth: our own round-to-nearest quantiser, a continuous
;             step exponent from our own table, gliding per sample
;   p5 LPF    high-shelf cut, LAST in the chain: our own first-order shelf,
;             -12 dB above a corner swept exponentially from 100 Hz (0)
;             to 16 kHz (126); 127 takes it out of circuit, bit for bit
;   p6 RANGE  MODE-DEPENDENT base: RING 2 Hz / 60 Hz (MF-102), SHIFT 2 Hz /
;             31.25 Hz (Bode 1630) -- knob field of r6+$c
;   p8 MODE   0 RING, 1 SHIFT DOWN, 2 SHIFT UP -- knob field of r6+$d
;   p10 AMPH  ring carrier L/R phase offset, BIPOLAR: -90..+88.6 deg, 0 at
;             the knob's centre (64); + puts R ahead, - puts L ahead. Knob
;             field of r6+$e
;
; ---- r7 slots -------------------------------------------------------------
; $00-$1c is laid out in the order the sample loop reads it: r4 walks it
; reading and r3 trails writing, one cycle an access against two or more for
; x:(r7+d). A word moved here moves the walk; keep the two together.
;   the glides lf_gset steps, in use then step:
;     $00/$01 MIX   $02/$03 GAIN/4   $04/$05 fdbk   $06/$07 amph offset
;     $08/$09 LPF c   $0a/$0b LPF kd   $0c/$0d carrier step
;   (per block, before the glide setup, the step slots hold the targets)
;     $0e duck depth e, 0 = none .. $7fffff = wet fully out (PERSISTENT)
;     $0f duck step, signed (per block)
;     $10 SRR rate in use, $11 its per-block step (before that, its target)
;     $12 SRR phase   $13/$14 held L/R
;     $15 BRR E in use (the one per-sample one-pole)   $16 its target
;     $17/$18 the shelf allpass's dropped bits, L/R
;     $19/$1a the shelf's x[n-1], L/R   $1b/$1c its ap[n-1], L/R
;   reached by displacement:
;     $1d running mode (PERSISTENT: the mode actually playing)
;     $1e MODE as the knob has it (per block)   $1f carrier phase
;     $21 range   $22 mode   $25 ptable base   $27 ring flag   $32 shift flag
;     $2c sin  $2d cos  $3d/$3e chain inputs L/R (per sample)
;     $37 r1/r2, the Hilbert ring's place, across blocks
;     $3b/$3c lastwet L/R (the feedback tap)
;   $40-$67 the Hilbert chains' state, a ring of two parity halves
;   $68-$6f their coefficients, written by init (chain A's four, then B's)
;   free: $20 $23 $24 $26 $28-$2b $2e-$31 $33-$36 $38-$3a $3f $70-$83
;   $84..$8a is host-owned: nothing there survives across calls, and
;   LOFI2 uses none of it (CHIP.md section 5).
; ---- boot garbage --------------------------------------------------------
; `init` zeroes $00..$83 from r7, as stock LO-FI's own init does
; (verify_dirty_state). Beyond that, the state tolerates garbage:
;   * carrier phase: any value is a legal phase, and A1 extraction wraps it.
;   * held pair: at worst one wrong sample before the first latch.
;   * SRR phase: init zeroes it, and it stays in 0 .. 1.0 by construction.
;
; CYCLES_FORWARD_BRANCHES
; The sample loop's one branch picks the modulator (RING or SHIFT, a
; MODEFORK) and jumps FORWARD, so the word span remains a ceiling (the SRR
; latch is branch-free, with Tccs). A backward one would be a loop
; the span counts once, which that declaration must never be used to hide.
;
; Every mpy and mac is x0,y1 / y0,x0 / x1,y0 / y1,x1 / y1,y0 -- operand
; orders dsp_asm encodes SIGNED (checked in the disassembly: no mpysu). AND and ASL leave A2 STALE and a store would
; then saturate, so every value passing through one leaves via a1 into a
; clean register first.
; ---------------------------------------------------------------------------

init:
; ---- every slot to zero (verify_dirty_state; AGENTS.md "a persistent slot
; that init does not clear"). r5, never r1: the FX1 dispatcher keeps the
; effect id in r1 across this call (verify_init_regs). $00..$83 is the whole
; block, so no per-slot census can go stale. The smoothed shelf coefficient
; at $08 starts at 0 and glides to its target over the first few hundred
; samples, which on silence produces nothing.
        clr     a
        move    r7,r5
        move    #>$ffffff,m5
        do      #$84,>lfiniz
        move    a,x:(r5)+
lfiniz:
        nop
; start fully ducked: the first block takes the knob's MODE and fades the
; wet in over the duck's 5 ms instead of starting it with a step
        move    #>$7fffff,x0
        move    x0,x:(r7+$0e)
; SRR's rate starts at 1.0 (a latch every sample) and glides to the knob's
        move    #$40,x0                  ; (short immediate: bits 23-16)
        move    x0,x:(r7+$10)
; the Hilbert chains' coefficients (c = a^2), chain A's four and then B's,
; and the ring's start
        move    r7,r5
        move    #>$68,n5
        move    #>$ffffff,m5
        nop
        nop
        move    (r5)+n5
        nop
        nop
        nop
        move    #>$3d5d02,x0
        move    x0,x:(r5)+
        move    #>$7027ed,x0
        move    x0,x:(r5)+
        move    #>$7d0126,x0
        move    x0,x:(r5)+
        move    #>$7fae0e,x0
        move    x0,x:(r5)+
        move    #>$14b481,x0
        move    x0,x:(r5)+
        move    #>$5dd3e4,x0
        move    x0,x:(r5)+
        move    #>$790138,x0
        move    x0,x:(r5)+
        move    #>$7ecbf4,x0
        move    x0,x:(r5)+
        move    r7,a
        add     #>$40,a
        move    a1,x:(r7+$37)
        rts

proc:
; ---- per-block knob decode ------------------------------------------------
        move    x:(r6+$1),a             ; m = MIX, value<<16
        and     #>$7fff00,a             ; the knob AND its LFO fraction (bits 15-8)
        move    a1,x0
        move    x0,x:(r7+$01)

        move    x:(r6+$c),a             ; RANGE, slot 6, knob field
        and     #>$7f0000,a
        move    a1,x0
        move    x0,x:(r7+$21)

        move    x:(r6+$d),a             ; MODE, slot 8, knob field
        and     #>$7f0000,a
        move    a1,x0
        move    x0,x:(r7+$1e)           ; MODE as the knob has it

; ---- the MODE duck --------------------------------------------------------
; A MODE change swaps one modulator for an unrelated one (or reverses the
; carrier, UP <-> DOWN),
; a step in the output. So the wet is ducked to dry over 5 ms, the running
; mode switches only once it is fully out, and the wet comes back over 5 ms.
; Only the running mode ($10) reaches the flags below, never the knob. The
; switch waits for a block boundary, so the wet may sit out for up to one
; block (16 samples) longer. MIX then runs at m*(1-e), exactly m when e = 0.
        move    x:(r7+$0e),a            ; e
        move    #>$7fff00,x1
        sub     x1,a                    ; >= 0: fully ducked
        move    x:(r7+$1d),b            ; the running mode
        tpl     x0,b                    ; fully ducked: take the knob's
        move    b,x:(r7+$1d)
        move    b,x:(r7+$22)            ; every flag below reads THIS
        move    x:(r7+$1e),a
        sub     b,a                     ; knob - running; Z when they agree
        move    #>$949c,b               ; +1/220.5 a sample: duck
        move    #>$ff6b64,y1            ; -1/220.5 a sample: recover
        teq     y1,b
        move    b,x:(r7+$0f)

; shift flag: 1 in MODE 1 and 2. Resolved at block setup with the ring flag.
        move    x:(r7+$22),a
        tst     a
        beq     lf_noshf
        move    #>$1,a
        bra     lf_shf
lf_noshf:
        clr     a
lf_shf:
        move    a,x:(r7+$32)

; The direction (DOWN vs UP) is the carrier's: see "the shifter's
; direction" below, after the step is known. Selector order is RING / DOWN /
; UP, so the encoder walks the sidebands in pitch order with RING at one end.

; fdbk = FDBK * 0.40. Inactive in RING by design: ring feedback is a
; harmonic-order generator, not a ladder, and was not wanted. The cap was
; 0.45 (BodeShift's) until sambanks/octabam#825: see the loop gain below.
        move    x:(r6+$2),a
        and     #>$7fff00,a             ; the knob AND its LFO fraction
        move    a1,x0
        move    #>$333333,y1            ; 0.40
        mpy     x0,y1,a
        move    a,x:(r7+$05)

; GAIN = 2^(k/64) on the same knob word, read only by the RING block. Stored
; as GAIN/4 (it reaches 3.96) and restored there with asl #2. k/64 = n + f:
; n is bit 23 of the doubled knob word, f the 23 bits below it, and
; 2^f = 1 + 0.66023 f + 0.33977 f^2 (exact at 0 and 1, within 0.023 dB
; between). h = 2^f / 2; GAIN/4 = h at n = 1, h/2 at n = 0. GAIN 0 is
; therefore exactly 0.25 * 4: unity, bit-exact.
        move    x:(r6+$2),a
        and     #>$7fff00,a             ; the knob AND its LFO fraction
        asl     #$1,a,a                 ; k/64: bit 23 = n, bits 22-0 = f
        move    a1,x1
        move    x1,a
        and     #>$7fffff,a
        move    a1,x0                   ; f
        move    #>$2a4135,a             ; 0.66023/2
        move    #>$15becb,y1            ; 0.33977/2
        mac     x0,y1,a                 ; 0.33012 + 0.16989 f
        move    a,y1
        move    #$40,a                   ; 0.5 (short immediate: bits 23-16)
        mac     x0,y1,a                 ; h = 2^f / 2
        move    a,x0
        asr     #$1,a,a
        move    a,y0                    ; h/2
        move    x1,b
        tst     b                       ; N: n = 1
        move    y0,a
        tmi     x0,a
        move    a,x:(r7+$03)            ; GAIN/4

; ring flag: 1 only in MODE 0. Resolved HERE, at block setup -- a dispatch
; inside the sample loop could not be priced by tools/cycle_count.py.
        move    x:(r7+$22),a
        tst     a
        bne     lf_noring
        move    #>$1,a
        bra     lf_ringf
lf_noring:
        clr     a
lf_ringf:
        move    a,x:(r7+$27)

; ---- BRR -> the quantiser's step exponent, from our own table ------------
; Our own quantiser (the loop below): y = round(x * 2^-E) * 2^E, E the step
; above the LSB in bits. The target E comes from the module's own table
; (manifest.py, BRR_E, 129 words after SRR_INC), indexed by the knob and
; interpolated by the knob word's LFO fraction; the loop glides to it.
; E is held as bits * 2^17: the whole bits in 22..17, the fraction below.
        move    #>$ffffff,m5
        move    #>$fab1e0,r5            ; the ptable's base, placed by the build
        move    r5,x:(r7+$25)           ; kept for SRR and the loop: the build
                                        ; wants the base literal exactly once
        move    x:(r6+$4),a
        and     #>$7fff00,a             ; the knob AND its fraction (bits 15-8)
        move    a1,x1
        asr     #$10,a,a
        add     #>$81,a                 ; k + 129
        move    a1,n5
        move    x1,a
        and     #>$00ff00,a
        asl     #$7,a,a
        move    a1,x0                   ; the fraction, Q23
        move    (r5)+n5
        move    p:(r5)+,y0              ; E[k]
        move    p:(r5),b                ; E[k+1]
        move    y0,a
        sub     a,b
        move    b,y1
        mpy     x0,y1,a
        add     y0,a
        move    a,x:(r7+$16)            ; the target; $29 glides to it

; ---- LPF -> the shelf's corner and depth, from our own table ------------
; A first-order high shelf of our own (the loop below): unity at DC, 1/4
; (-12.04 dB) at Nyquist, no resonance, so its gain never exceeds 1 at any
; frequency -- safe inside a feedback loop. The corner is the allpass
; coefficient c from the module's own table (manifest.py, LPF_C, 129 words
; at +387), an exponential sweep of the allpass break frequency from 100 Hz
; at 0 to 16 kHz at 126, indexed by the knob and interpolated by its LFO
; fraction. The depth kd is 3/4 at 0..126 and 0 at 127, where the shelf is
; out of circuit bit for bit. The loop glides both.
        move    x:(r6+$5),a
        and     #>$7fff00,a             ; the knob AND its fraction (bits 15-8)
        move    a1,x1
        asr     #$10,a,a
        move    a1,y0                   ; k
        add     #>$183,a                ; k + 387
        move    a1,n5
        move    #$60,b                   ; kd = 3/4: the shelf in (short immediate: bits 23-16)
        move    #$00,x0                  ; (short immediate: bits 23-16)
        move    y0,a
        sub     #>$7f,a
        teq     x0,b                    ; k = 127: out
        move    b,x:(r7+$0b)            ; kd target; $0a glides to it
        move    x1,a
        and     #>$00ff00,a
        asl     #$7,a,a
        move    a1,x0                   ; the fraction, Q23
        move    x:(r7+$25),r5           ; the ptable's base (m5 set above)
        move    (r5)+n5
        move    p:(r5)+,y0              ; c[k]
        move    p:(r5),b                ; c[k+1]
        move    y0,a
        sub     a,b
        move    b,y1
        mpy     x0,y1,a
        add     y0,a
        move    a,x:(r7+$09)            ; c target; $08 glides to it

; ---- SRR -> the hold's rate, from our own table -------------------------
; A fractional sample-and-hold: a phase advances by `inc` a sample and the
; held pair is re-latched on each wrap, so the hold lasts 1/inc samples on
; average. inc comes from the module's own 129-word table (manifest.py,
; SRR_INC), indexed by the knob and interpolated by the knob word's bits
; 15-8 -- the fraction an LFO leaves there, which is what lets a modulated
; SRR sweep smoothly instead of in 128 steps.
;
; The curve is stock LO-FI's as MEASURED ON THE UNIT (10 Oct 2026, a 1 kHz
; tone over USB, the rate read from the image positions): 8,018 Hz at 64,
; 3,564 Hz at 127. As a hold length L(k) = (k+128)^2/4096 - 3.5 samples,
; floored at 1: 1 at 0, 5.50 at 64, 12.37 at 127.
;
; Phase units: 1.0 = $400000, so inc runs up to exactly 1.0 (a latch every
; sample, no reduction) without leaving Q23.
        move    #>$ffffff,m5
        move    x:(r7+$25),r5           ; the ptable's base: SRR_INC
        move    x:(r6+$3),a
        and     #>$7fff00,a             ; the knob AND its fraction (bits 15-8)
        move    a1,x1
        asr     #$10,a,a
        move    a1,n5                   ; k, 0..127
        move    x1,a
        and     #>$00ff00,a
        asl     #$7,a,a
        move    a1,x0                   ; the fraction, Q23
        move    (r5)+n5
        move    p:(r5)+,y0              ; inc[k]
        move    p:(r5),b                ; inc[k+1]
        move    y0,a
        sub     a,b
        move    b,y1
        mpy     x0,y1,a                 ; frac * (inc[k+1] - inc[k])
        add     y0,a
        move    a,x:(r7+$11)            ; the rate's target; $17 glides to it

; ---- FREQ -> carrier step, SIX OCTAVES, EXPONENTIAL ----------------------
; The MF-102's ranges are 2-130 Hz and 60-4000 Hz, both six octaves, so the
; taper is exponential -- constant cents per degree of rotation. Neither
; BodeShift nor Character has this; both use squared tapers, which cramp the
; bottom of a carrier knob and coarsen the top.
;
; step is WarpFold's convention: the phase spans the full 24 bits as one
; cycle, so a Q23 value of 1.0 is half a cycle and step = 2*f/fs.
;   base step, f=0:  LOW  2 Hz -> $0002f9      HIGH 60 Hz -> $00593d
;
; ⚠️ NO ZERO. FREQ=0 is the base frequency, not silence. Character's
; "skip the multiply at step 0" gate does not apply and the cycle count must
; assume the carrier always runs.
; The base depends on MODE as well as RANGE, because the two effects have
; different ancestors. RING follows the MF-102: 2-130 Hz and 60-4000 Hz.
; SHIFT follows the Bode 1630, whose exponential scale is 2 Hz to 2 kHz --
; so LOW keeps the same 2 Hz floor and HIGH starts at 31.25 Hz, six octaves
; from which is exactly 2000 Hz. The 1630's four LINEAR scales are
; deliberately not offered: MODE already picks the direction they exist for.
        move    x:(r7+$32),a            ; shift?
        tst     a
        bne     lf_sbase
        move    x:(r7+$21),a            ; RING bases
        tst     a
        beq     lf_rlow
        move    #>$00593d,x0            ; HIGH: 60 Hz
        bra     lf_rdone
lf_rlow:
        move    #>$0002f9,x0            ; LOW: 2 Hz
        bra     lf_rdone
lf_sbase:
        move    x:(r7+$21),a            ; SHIFT bases
        tst     a
        beq     lf_slow
        move    #>$002e71,x0            ; HIGH: 31.25 Hz -> 2 kHz at the top
        bra     lf_rdone
lf_slow:
        move    #>$0002f9,x0            ; LOW: 2 Hz
lf_rdone:
        move    x0,x:(r7+$0d)           ; park the base step

; t = 0.75 * knob, so the six octaves land in bits 22..20 (integer) and the
; rest is the fraction. The knob word IS knob/128, so t = 6*knob/128 / 8.
; The knob's LFO fraction (bits 15-8) is KEPT: one knob step is 6/128 of an
; octave, 56 cents, so an LFO on FREQ needs the bits between the steps.
        move    x:(r6+$0),a
        and     #>$7fff00,a             ; the knob AND its fraction
        move    a1,x0
        move    #$60,y1                  ; 0.75 (short immediate: bits 23-16)
        mpy     x0,y1,a
        move    a1,x1                   ; t

        move    x1,a                    ; n = whole octaves, 0..5
        and     #>$700000,a
        move    a1,x0
        move    x0,a
        asr     #$14,a,a
        move    a1,y0                   ; the octave shift count

        move    x1,a                    ; f = fractional octave, back to [0,1)
        and     #>$0fffff,a
        move    a1,x0
        move    x0,a
        asl     #$3,a,a
        move    a1,x1                   ; f

; h = 2^f / 2, quadratic: 0.5 + f*(0.328125 + f*0.171875). Halved because
; 2^f reaches 2.0, which Q23 cannot hold; the octave shift below puts it
; back. The coefficients sum to exactly 1.0 so h(1) = 1.0 exactly and the
; octave boundaries are seamless. Worst-case error is about 5 cents near
; f = 0.25 -- inaudible on a carrier, and the alternative is a cubic.
        move    x1,x0
        move    #$16,y1                  ; 0.171875 (short immediate: bits 23-16)
        mpy     x0,y1,a
        add     #>$2a0000,a             ; + 0.328125
        move    a,y1
        move    x1,x0                   ; f
        mpy     x0,y1,a
        add     #>$400000,a             ; + 0.5
        move    a,y1                    ; h, in [0.5, 1.0)

; step = base * h, then shifted up (n+1) times: the +1 undoes h's halving.
        move    x:(r7+$0d),x0
        mpy     x0,y1,a
        asl     #$1,a,a
        move    a1,x0
        move    x0,a
        move    a,x:(r7+$0d)
        move    y0,b                    ; ⚠️ a `do` with a count of 0 runs
        tst     b                       ;  65536 times, so guard it
        beq     lf_noct
        move    x:(r7+$0d),a
        do      y0,>lf_octl
        asl     #$1,a,a
        move    a1,x0
        move    x0,a
lf_octl:
        nop
        move    a,x:(r7+$0d)
lf_noct:

; ---- AMPH -> the L/R carrier phase offset --------------------------------
; BIPOLAR: the phase word spans one
; cycle over 24 bits, so the knob word less $400000 (knob 64) is exactly
; -1/4..+1/4 cycle: -90..+88.6 degrees, 1.4 a step, 0 at the centre. Every
; distinct stereo motion of a ring mod lives inside +-90 (theta and
; 180-theta give the same envelope, lead and lag swapped); the sign says
; which channel leads. Wraps in A1 exactly as the phase itself does.
        move    x:(r6+$e),a
        and     #>$7fff00,a             ; the knob AND its LFO fraction
        sub     #>$400000,a
        move    a1,x0
        move    x0,x:(r7+$07)

; ---- the shifter's direction -------------------------------------------
; DOWN runs the carrier backwards: sin(-t) = -sin(t) while cos is even, so
; I*cos + Q*sin(-t) is I*cos - Q*sin(t), the lower sideband, with no sign
; multiply in the sample loop. The target step is negated for DOWN, and the
; step in use is given the same sign here, so a MODE change (made only once
; the wet is fully ducked) never glides the carrier through 0 Hz. RING and
; UP run forwards.
        move    x:(r7+$0c),a
        abs     a
        move    a,x:(r7+$0c)
        move    x:(r7+$22),a
        move    #>$10000,x0
        cmp     x0,a                    ; MODE 1 = DOWN?
        bne     lf_fwd
        move    x:(r7+$0d),a
        neg     a
        move    a,x:(r7+$0d)
        move    x:(r7+$0c),a
        neg     a
        move    a,x:(r7+$0c)
lf_fwd:

; ---- the glides' per-block steps -----------------------------------------
; Each continuous knob but BRR's E (which keeps the per-sample one-pole, in
; the loop) glides toward its target as a one-pole at the block
; rate (63/64 a sample over 16 samples, the per-sample glide's own rate),
; spread over the block as a linear ramp: lf_gset works out the step once
; per block and the loop only adds it (4 words a glide, no call). When the
; step rounds to nothing the value snaps onto the target, so 0, unity and
; the LPF bypass are still exact, as with the per-sample glide. The step is parked in the TARGET's slot: every
; target is recomputed above at each block and read nowhere else.
        move    x:(r7+$0d),y0
        move    x:(r7+$0c),x0
        bsr     lf_gset
        move    x0,x:(r7+$0c)
        move    x1,x:(r7+$0d)
        move    x:(r7+$01),y0
        move    x:(r7+$00),x0
        bsr     lf_gset
        move    x0,x:(r7+$00)
        move    x1,x:(r7+$01)
        move    x:(r7+$03),y0
        move    x:(r7+$02),x0
        bsr     lf_gset
        move    x0,x:(r7+$02)
        move    x1,x:(r7+$03)
        move    x:(r7+$05),y0
        move    x:(r7+$04),x0
        bsr     lf_gset
        move    x0,x:(r7+$04)
        move    x1,x:(r7+$05)
        move    x:(r7+$07),y0
        move    x:(r7+$06),x0
        bsr     lf_gset
        move    x0,x:(r7+$06)
        move    x1,x:(r7+$07)
        move    x:(r7+$09),y0
        move    x:(r7+$08),x0
        bsr     lf_gset
        move    x0,x:(r7+$08)
        move    x1,x:(r7+$09)
        move    x:(r7+$0b),y0
        move    x:(r7+$0a),x0
        bsr     lf_gset
        move    x0,x:(r7+$0a)
        move    x1,x:(r7+$0b)
        move    x:(r7+$11),y0
        move    x:(r7+$10),x0
        bsr     lf_gset
        move    x0,x:(r7+$10)
        move    x1,x:(r7+$11)

; ---- sample loop ----------------------------------------------------------
        move    #>$1,n0
; the Hilbert ring: r1 reads and r2 writes, both from where the last block left
; them; n1/n2 reach the other half's I pair; r6 rings round the coefficients
        move    x:(r7+$37),r1
        move    x:(r7+$37),r2
        move    #>$27,m1
        move    #>$27,m2
        move    #>$8,n1
        move    #>$9,n2
        move    r7,r6
        move    #>$68,n6
        move    #>$ffffff,m6
        nop
        nop
        move    (r6)+n6
        move    #>$7,m6
        move    #>$2,n3                 ; r3: in-use slot to in-use slot
        move    #>$ffffff,m3
        move    #>$ffffff,m4
; r5 = BRR_M (the ptable + 258) for the whole loop; read as p:(r5+n5)
        move    x:(r7+$25),a
        add     #>$102,a
        move    a1,r5
        do      n7,>lf_end
; The continuous knobs glide to the block's values (lf_gset's per-block step,
; added here each sample; about 1.5 ms), so a turned knob or an LFO sweeps
; instead of stepping at the block rate. In use then step, at $00..$0d: r4
; walks the pairs reading, r3 trails writing each new in-use value (n3 = 2),
; and every store rides an add, alternating a and b. Both pointers carry on
; from $0e after the modulator.
        move    r7,r4
        move    r7,r3
        move    x:(r4)+,b               ; MIX in use
        move    x:(r4)+,x0              ; its step
        add     x0,b      x:(r4)+,a     ; MIX'       ; a = GAIN in use
        move    x:(r4)+,x0
        add     x0,a      b,x:(r3)+n3   ; GAIN'      ; MIX' stored
        move    x:(r4)+,b               ; FDBK in use
        move    x:(r4)+,x0
        add     x0,b      a,x:(r3)+n3   ; FDBK'      ; GAIN' stored
        move    x:(r4)+,a               ; AMPH in use
        move    x:(r4)+,x0
        add     x0,a      b,x:(r3)+n3   ; AMPH'      ; FDBK' stored
        move    x:(r4)+,b               ; LPF c in use
        move    x:(r4)+,x0
        add     x0,b      a,x:(r3)+n3   ; c'         ; AMPH' stored
        move    x:(r4)+,a               ; LPF kd in use
        move    x:(r4)+,x0
        add     x0,a      b,x:(r3)+n3   ; kd'        ; c' stored
        move    x:(r4)+,b               ; carrier step in use
        move    x:(r4)+,x0
        add     x0,b      a,x:(r3)+n3   ; carrier'   ; kd' stored
        move    b,x:(r3)+n3             ; carrier' stored
        move    b,y0                    ; the step in use, for whichever modulator

; MODEFORK_BEGIN
; ---- RING or SHIFT: both arms leave v L in x0 and v R in x1 (limited). The
; dry pair is read in place from x:(r0), which nothing writes until the end.
        move    x:(r7+$27),a
        tst     a
        beq     lf_shift
; MODEFORK_MID
; ---- MODULATOR: ring mod, MODE 0 -----------------------------------------
; carrier: WarpFold's parabolic sine 4*p*(1-|p|) on a phase wrapped by A1
; extraction -- continuous at the wrap, exact +/-1 peaks. R reads the same
; shape at p + AMPH. L in a, R in b, side by side.
        move    x:(r7+$1f),a
        add     y0,a
        move    x:(r7+$06),y1
        move    a1,x0
        move    x0,x:(r7+$1f)
        move    x0,a
        move    x0,b
        add     y1,b
        move    #$80,y1
        move    b1,x1
        move    x1,b
        abs     a
        abs     b
        add     y1,a
        add     y1,b
        neg     a
        neg     b
        move    a,y0
        mpy     y0,x0,a           b,y0
        mpy     x1,y0,b
        asl     #$2,a,a
        asl     #$2,b,b
        move    a,y0
        move    x:(r0)+,x0
        mpy     y0,x0,a           b,y0
        move    x:(r0)-,x0
        mpy     y0,x0,b
        move    x:(r7+$02),y1
        move    a,x0
        mpy     x0,y1,a           b,x0
        mpy     x0,y1,b
        asl     #$2,a,a
        asl     #$2,b,b
        move    a,x0
        move    b,x1
        bra     lf_join
; MODEFORK_MID
lf_shift:
; ---- MODULATOR: frequency shifter, MODE 1 (DOWN) and 2 (UP) --------------
; STEREO: two independent Hilbert pairs, one shared oscillator, so the image
; survives at MIX=127.
; in = 0.5*dry + fdbk*lastwet, per channel. The x2 that forms the wet is
; INSIDE the loop, so the loop gain is 2*fdbk, not fdbk: 0.8 at the cap.
; The Hilbert pair cannot shift DC or Nyquist (every section is -1 at
; z = +-1), so the worst two-pass gain is (2 fdbk)^2 sqrt(2): 0.905 at 0.40.
; At the old 0.45 it was 1.15, and FDBK 124-127 self-oscillated (#825).
        move    x:(r7+$04),y1
        move    x:(r0)+,a
        asr     a                 x:(r0)-,b
        asr     b
        move    x:(r7+$3b),x0
        mac     x0,y1,a
        move    x:(r7+$3c),x1
        mac     y1,x1,b
        move    a,x:(r7+$3d)
        move    b,x:(r7+$3e)
; the oscillator, once for both channels: sin(pi*p) and, a quarter turn on,
; cos, side by side. The parabola 4p(1-|p|) refined by the 0.775/0.225
; correction: y = 4p(1-|p|), out = 0.225 y|y| + 0.775 y
        move    x:(r7+$1f),a
        add     y0,a
        move    #$40,y1
        move    a1,x0
        move    x0,x:(r7+$1f)
        move    x0,a
        move    x0,b
        add     y1,b
        move    #$80,y1
        move    b1,x1
        move    x1,b
        abs     a
        abs     b
        add     y1,a
        add     y1,b
        neg     a
        neg     b
        move    a,y0
        mpy     y0,x0,a           b,y0
        mpy     x1,y0,b
        asl     #$2,a,a
        asl     #$2,b,b
        move    a,x0
        abs     a                 b,x1
        abs     b
        move    a,y0
        mpy     y0,x0,a           b,y0
        mpy     x1,y0,b
        move    #>$1ccccd,y1
        move    a,y0
        mpy     y1,y0,a           b,y0
        mpy     y1,y0,b
        move    #>$633333,y1
        mac     x0,y1,a
        mac     y1,x1,b
        move    a,x:(r7+$2c)
        move    b,x:(r7+$2d)
; ---- the four Hilbert chains ---------------------------------------------
; Each section is H(z) = (c - z^-2)/(1 - c z^-2), Olli Niemitalo's 90-degree
; allpass, so c = a^2:
;   y[n] = c*(x[n] + y[n-2]) - x[n-2]
; His published values are the a's (chain A 0.6923877778065, 0.9360654322959,
; 0.9882295226860, 0.9987488452737; chain B 0.4021921162426, 0.8561710882420,
; 0.9722909545651, 0.9952884791278); loading a unsquared bends the I/Q
; difference off 90 degrees and costs some 30 dB of image rejection at 3-5
; kHz. verify_lofi2 gates the image across the band.
;
; SHARED STATE. A section's input is the previous section's output, so its
; x[n-2] IS that section's y[n-2]: one word serves both. A chain keeps its
; input and four outputs, five words, not eight.
; PARITY. Only n-2 is read, so even and odd samples are independent. The
; ring holds two halves of 20 words ($40-$53, $54-$67); m1 = m2 = 39 wraps
; r1 and r2 round it, so each sample takes the other half with no setup.
; r7 is $100-aligned, so $40 is a legal base for a modulo of 40.
; A half, in the order the pointers walk it (r1 reads ahead of r2's writes):
;   inL inR  y0L y0R  y1L y1R  y2L y2R  y3L y3R    chain A, then chain B
; L AND R SIDE BY SIDE: one coefficient load a pair of sections, and each
; channel's arithmetic fills the other's wait. Eight cycles a pair, no stall.
; x0/x1 = the L/R word at n-2 (first x[n-2], then y[n-2]), y0 = the input in
; hand, y1 = c, walked by r6 round its own ring of eight at $68 (m6 = 7).
; Do not reorder; nothing else in the loop may move r1, r2 or r6.
        move    x:(r6)+,y1
        move    x:(r7+$3d),y0
        move    x:(r1)+,x0
        mpy     y1,y0,a           y0,x:(r2)+
        move    x:(r7+$3e),y0
        move    x:(r1)+,x1
        mpy     y1,y0,b           y0,x:(r2)+
        sub     x0,a              x:(r1)+,x0
        mac     x0,y1,a
        sub     x1,b              x:(r1)+,x1
        mac     y1,x1,b           x:(r6)+,y1
        move    a,y0
        mpy     y1,y0,a           y0,x:(r2)+
        move    b,y0
        mpy     y1,y0,b           y0,x:(r2)+
        sub     x0,a              x:(r1)+,x0
        mac     x0,y1,a
        sub     x1,b              x:(r1)+,x1
        mac     y1,x1,b           x:(r6)+,y1
        move    a,y0
        mpy     y1,y0,a           y0,x:(r2)+
        move    b,y0
        mpy     y1,y0,b           y0,x:(r2)+
        sub     x0,a              x:(r1)+,x0
        mac     x0,y1,a
        sub     x1,b              x:(r1)+,x1
        mac     y1,x1,b           x:(r6)+,y1
        move    a,y0
        mpy     y1,y0,a           y0,x:(r2)+
        move    b,y0
        mpy     y1,y0,b           y0,x:(r2)+
        sub     x0,a              x:(r1)+,x0
        mac     x0,y1,a
        sub     x1,b              x:(r1)+,x1
        mac     y1,x1,b
        move    a,x:(r2)+
        move    b,x:(r2)+
        move    x:(r6)+,y1
        move    x:(r7+$3d),y0
        move    x:(r1)+,x0
        mpy     y1,y0,a           y0,x:(r2)+
        move    x:(r7+$3e),y0
        move    x:(r1)+,x1
        mpy     y1,y0,b           y0,x:(r2)+
        sub     x0,a              x:(r1)+,x0
        mac     x0,y1,a
        sub     x1,b              x:(r1)+,x1
        mac     y1,x1,b           x:(r6)+,y1
        move    a,y0
        mpy     y1,y0,a           y0,x:(r2)+
        move    b,y0
        mpy     y1,y0,b           y0,x:(r2)+
        sub     x0,a              x:(r1)+,x0
        mac     x0,y1,a
        sub     x1,b              x:(r1)+,x1
        mac     y1,x1,b           x:(r6)+,y1
        move    a,y0
        mpy     y1,y0,a           y0,x:(r2)+
        move    b,y0
        mpy     y1,y0,b           y0,x:(r2)+
        sub     x0,a              x:(r1)+,x0
        mac     x0,y1,a
        sub     x1,b              x:(r1)+,x1
        mac     y1,x1,b           x:(r6)+,y1
        move    a,y0
        mpy     y1,y0,a           y0,x:(r2)+
        move    b,y0
        mpy     y1,y0,b           y0,x:(r2)+
        sub     x0,a              x:(r1)+,x0
        mac     x0,y1,a
        sub     x1,b              x:(r1)+,x1
        mac     y1,x1,b
        move    a,x:(r2)+
        move    b,x:(r2)+
; ---- the sidebands: wet = 2*(I*cos + Q*sin), the direction already in sin.
; Q = chain B's output (a/b). I = chain A's delayed one sample: its y3 in the
; OTHER half, eight and nine words on from the pointers' place.
        move    x:(r7+$2d),y1
        move    a,x1
        move    b,y0
        move    x:(r1+n1),x0
        mpy     x0,y1,a
        move    x:(r2+n2),x0
        mpy     x0,y1,b
        move    a,x0
        move    x:(r7+$2c),y1
        mpy     y1,x1,a           b,x1
        mpy     y1,y0,b
        add     x0,a
        add     x1,b
        asl     a
        asl     b
        move    a,x:(r7+$3b)
        move    b,x:(r7+$3c)
        move    a,x0
        move    b,x1
lf_join:
; MODEFORK_END
; ---- the MODE duck, per sample: e moves one step toward its target -------
; Floored at 0 by tmi, capped near 1 by the store's limiter. y1 = m*(1-e),
; exactly m at e = 0.
        move    x:(r4)+,a
        move    x:(r4)+,y0
        add     y0,a
        move    #$00,y0
        tmi     y0,a
        move    x:(r7+$00),y1
        move    a,x:(r3)+n3
        move    a,y0
        mpy     y1,y0,b
        tfr     y1,a
        sub     b,a
; ---- MIX: crossfade the MODULATOR against the dry, HERE ------------------
; MIX is the modulator's depth, NOT a global wet/dry: SRR and BRR run on the
; result UNCONDITIONALLY and stay live at MIX=0, as stock LO-FI's do.
;   out = dry + m*(v - dry), the halve/double straddle keeping the difference
;   inside the accumulator when v and dry have opposite signs.
; There is therefore NO single-knob bypass: MIX 0, SRR 0 and BRR 0 together.
        tfr     x1,b              x:(r0)+,y0
        move    a,y1
        tfr     x0,a              x:(r0)-,x1
        sub     y0,a
        sub     x1,b
        asr     a
        asr     b
        move    a,x0
        mpy     x0,y1,a           b,x0
        mpy     x0,y1,b
        asl     a
        asl     b
        add     y0,a
        add     x1,b
        move    a,y0
        move    b,x1
; ---- SRR: glide the rate, advance the phase, latch the MODULATED pair ---
; y0/x1 = the modulated pair. The one compare drives all three Tccs, and only
; moves sit between them (AGENTS.md, the shared-compare trap).
        move    x:(r4)+,a
        move    x:(r4)+,x0
        add     x0,a              x:(r4)+,b
        move    #$40,y1
        move    a,x:(r3)+n3
        move    a,x0
        add     x0,b
        tfr     b,a
        sub     y1,a
        tge     a,b
        move    x:(r4)+,a
        tge     y0,a
        move    b,x:(r3)+
        move    x:(r4)+,b
        tge     x1,b
        move    a,x:(r3)+
        move    b,x:(r3)+
        move    a,x0
        move    b,x1
; ---- BRR: glide E, then the shift and the mantissa pair, once a sample ---
; E moves 1/64 of the way to its target each sample and snaps to it when
; that step rounds to nothing. The step is reloaded through a register
; before the test: `asr` leaves a remainder in a0 and Z needs all 56 bits.
; The one glide NOT on lf_gset's per-block ramp: E is the exponent of a step
; that is mostly noise, so its trajectory is kept exactly as it was.
; x0/x1 = held L/R, kept for the E = 0 path.
        move    x:(r4)+,b
        move    x:(r4)+,y0
        tfr     y0,a
        sub     b,a
        asr     #$6,a,a
        move    a,y1
        add     y1,b
        tfr     y1,a
        tst     a
        teq     y0,b
        move    b,x:(r3)+n3
        move    b,a
; n = whole bits (a variable shift, y0), j = the fraction to 1/128 bit.
; r5 = BRR_M: m = M[j] = 2^-(j/128); 1/(2m) = M[128-j], its index in n5 while
; the first products run, so neither table read waits for its address.
        asr     #$a,a,a
        and     #>$7f,a
        move    a1,y1
        move    y1,n5
        move    b,a
        asr     #$11,a,a
        move    #>$80,b
        sub     y1,b
        move    a1,y0
        move    p:(r5+n5),y1
; quantise: round(x * 2^-E) * 2^E, the mantissa and then the whole shift
        mpy     x0,y1,a           b1,n5
        mpy     y1,x1,b
        asr     y0,a,a
        asr     y0,b,b
        rnd     a
        rnd     b
        asl     y0,a,a
        asl     y0,b,b
        move    p:(r5+n5),y1
        move    a,y0
        mpy     y1,y0,a           b,y0
        mpy     y1,y0,b
        asl     a
        asl     b
        move    a,y0
; E = 0: the held sample, untouched
        move    x:(r7+$15),a
        tst     a
        move    y0,a
        teq     x0,a
        teq     x1,b
; ---- the shelf, LAST in the chain ----------------------------------------
;   ap[n] = c*ap[n-1] + x[n-1] - c*x[n]      a first-order allpass
;   y     = x - kd*(x - ap)/2                 = (5/8)x + (3/8)ap at kd = 3/4
; At DC ap = x (y = x); at Nyquist ap = -x (y = x/4). kd = 0 is y = x exactly.
; The allpass keeps the bits its store drops (a0/b0) and adds them back the
; next sample: first-order error feedback, so the rounding error is
; high-passed and cannot pile up into a dead band when c is near 1.
; x0/x1 = x[n] L/R. The two output stores step r0 to the next frame.
        clr     a                 a,x0
        clr     b                 b,x1
        move    x:(r4)+,a0
        move    x:(r4)+,b0
        move    x:(r7+$08),y1
        mac     -x0,y1,a          x:(r4)+,y0
        mac     -y1,x1,b
        add     y0,a              x:(r4)+,y0
        add     y0,b              x:(r4)+,y0
        mac     y1,y0,a           x:(r4)+,y0
        mac     y1,y0,b
        move    x:(r7+$0a),y1
        move    a,y0
        move    a0,x:(r3)+
        tfr     x0,a              b0,x:(r3)+
        sub     y0,a              x0,x:(r3)+
        asr     a                 x1,x:(r3)+
        move    y0,x:(r3)+
        move    a,y0
        tfr     x0,a              b,x0
        mac     -y1,y0,a          x0,x:(r3)+
        tfr     x1,b
        sub     x0,b              a,x:(r0)+
        asr     b
        move    b,y0
        tfr     x1,b
        mac     -y1,y0,b
        move    b,x:(r0)+
lf_end:
        nop
; the ring's place, and the linear modes back for whoever runs next
        move    r1,x:(r7+$37)
        move    #>$ffffff,m1
        move    #>$ffffff,m2
        move    #>$ffffff,m6
        rts
; ---------------------------------------------------------------------------
; lf_gset: one glide's step for this block. In: y0 = target, x0 = the value
; in use. Out: x1 = the per-sample step, (target - in use) * K with
; K = (1 - (63/64)^16) / 16, so a full block moves it as far as sixteen
; samples of the 1/64 one-pole would; x0 = the value in use, snapped onto
; the target when the step rounds to nothing (within about 72 LSB below it;
; from above the step is at least -1, so it walks down and snaps once it
; lands under). Uses a, b, x0, x1, y1.
; ---------------------------------------------------------------------------
lf_gset:
        move    x0,b                    ; in use
        move    y0,a
        sub     x0,a                    ; target - in use: up to +-2 (c is
        asr     a                       ;  signed), so halved, and K doubled
        move    a,x0
        move    #>$39052,y1             ; 2K
        mpy     x0,y1,a
        move    a,x1                    ; the step
        move    x1,a                    ; reloaded: Z needs all 56 bits clear
        tst     a
        bne     lf_gdone
        move    y0,b                    ; the step rounds to nothing: snap
lf_gdone:
        move    b,x0
        rts
