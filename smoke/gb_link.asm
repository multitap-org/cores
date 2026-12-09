; Link cable test content for Game Boy cores: two consoles exchange bytes
; over the serial port, forever. Written for this repository (no third-party
; ROM needed). Assemble with rgbds (as scripts/smoke.sh does gb.asm):
;   rgbasm -o gb_link.o gb_link.asm && rgblink -o gb_link.gb gb_link.o
;   rgbfix -v -p 0xFF -t LINKTEST gb_link.gb
;
; START held when it starts (after the boot ROM): this console clocks the
; transfers (internal clock), sending $10, $11, $12...; otherwise it waits to
; be clocked (external clock), sending $A0, $A1, $A2...
; Work RAM: $C000 = bytes exchanged (wraps), $C001 = the last byte received,
; $C002 = the role (1 clocks, 2 is clocked). host-libretro's
; libretro_link_pair runs two consoles with it and reads these.

SECTION "entry", ROM0[$100]
    nop
    jp start
    ds $150 - @, 0

SECTION "main", ROM0[$150]
start:
    di
    ld sp, $DFFF
    xor a
    ld [$C000], a
    ld [$C001], a
    ld [$C002], a
    ld a, $10               ; P1: the action buttons
    ldh [$FF00], a
    ldh a, [$FF00]
    ldh a, [$FF00]
    and $08                 ; START (0 = held)
    jr z, clocks

is_clocked:
    ld a, 2
    ld [$C002], a
    ld b, $A0
.next:
    ld a, b
    ldh [$FF01], a          ; SB: the byte to send
    ld a, $80
    ldh [$FF02], a          ; SC: armed, external clock
.wait:
    ldh a, [$FF02]
    bit 7, a
    jr nz, .wait
    ldh a, [$FF01]
    ld [$C001], a
    ld hl, $C000
    inc [hl]
    inc b
    jr .next

clocks:
    ld a, 1
    ld [$C002], a
    ld b, $10
.next:
    ld de, 1000             ; a few milliseconds between bytes
.delay:
    dec de
    ld a, d
    or e
    jr nz, .delay
    ld a, b
    ldh [$FF01], a
    ld a, $81
    ldh [$FF02], a          ; SC: start, internal clock
.wait:
    ldh a, [$FF02]
    bit 7, a
    jr nz, .wait
    ldh a, [$FF01]
    ld [$C001], a
    ld hl, $C000
    inc [hl]
    inc b
    jr .next
