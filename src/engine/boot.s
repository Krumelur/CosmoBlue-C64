; =====================================================================================
; EasyFlash boot code (bank 0, ROMH). After a reset the cartridge starts in Ultimax
; mode: this 8K appear at $e000 and the CPU sees RAM only at $0000-$0fff.
; The boot code copies a small stub to $0100 and runs it there. The stub switches to
; 16K mode, initialises the I/O like the KERNAL, copies the engine image (banks 1..,
; from $8000) to $0800 and the music service (#72), which follows it on the cartridge,
; to MUSIC_HI*256 ($7200), turns the cartridge off and starts the engine at $0800.
;
; ENGINE_PAGES and MUSIC_PAGES (256 byte pages of the two images) and MUSIC_HI are set
; by tools/make_crt.py.
; =====================================================================================
.import __STUB_LOAD__, __STUB_RUN__, __STUB_SIZE__

EF_BANK  = $de00
EF_CTRL  = $de02
src      = $fb
dst      = $fd

.segment "CODE"
reset:
        sei
        ldx #$ff
        txs
        cld
        lda #0
        sta $d011               ; screen off
        sta $d020
        ldx #<(__STUB_SIZE__ - 1)
@c:     lda __STUB_LOAD__,x
        sta __STUB_RUN__,x
        dex
        bpl @c
        jmp stub

nmi:    rti

.segment "STUB"
stub:
        lda #$07                ; 16K mode: bank at $8000-$bfff, KERNAL at $e000
        sta EF_CTRL
        lda #$37
        sta $01
        lda #$2f
        sta $00
        jsr $ff84               ; KERNAL IOINIT (CIAs, VIC bank, like after a normal reset)
        sei
        lda #1
        sta bank
        sta EF_BANK
        lda #0
        sta src
        sta dst
        lda #$80
        sta src+1
        lda #$08
        sta dst+1
        ldx #ENGINE_PAGES
        jsr copy
        lda #MUSIC_HI           ; the music service follows the engine on the cartridge
        sta dst+1
        ldx #MUSIC_PAGES
        jsr copy
        lda #$04                ; cartridge off: RAM everywhere
        sta EF_CTRL
        jmp $0800

; X pages from src (banks from 'bank' on) to dst
copy:   ldy #0
@l:     lda (src),y
        sta (dst),y
        iny
        bne @l
        inc dst+1
        inc src+1
        lda src+1
        cmp #$c0
        bne @n
        lda #$80
        sta src+1
        inc bank
        lda bank
        sta EF_BANK
@n:     dex
        bne @l
        rts
bank:   .byte 0

.segment "VECTORS"
        .word nmi, reset, nmi
