; Bank 14. Keep v37's stock self-test save/restore and its caller check.
; The game uses the HAL power-on path, substituting a clip only at its tail.
.area EFFECTS (ABS,CODE)
.org 0x7a00
    sjmp validate
.org 0x7a2f
    ljmp game_power
.org 0x36fb
    ljmp power_tail
.org 0x7a71
validate:
    mov dptr,#0x6966
    movx a,@dptr
    jz discard
    clr c
    subb a,#4
    jnc discard
    mov dptr,#0xe1d5
    movx a,@dptr
    cjne a,#0xd4,discard
    mov dptr,#0xe7c6
    movx a,@dptr
    cjne a,#1,discard
    mov dptr,#0x6966
    movx a,@dptr
    swap a
    mov r7,a
    lcall status_set
    ; Honour Samsung's user and speaker mute gates before touching the route.
    mov dptr,#0xed98
    movx a,@dptr
    jnz discard
    mov dptr,#0xe680
    movx a,@dptr
    jnz discard
    mov dptr,#0xe564
    movx a,@dptr
    jz discard
    mov r7,#1
    ljmp 0x7a02
discard:
    ret

game_power:
    mov dptr,#0x6966
    movx a,@dptr
    push acc                 ; clip ID below return address of the power path
    mov dptr,#0xe564
    movx a,@dptr
    mov r5,a
    mov r7,#1
    lcall 0x3661
after_power:
    pop acc
    ret

power_tail:
    ; Samsung arrives here with selector zero. A stock caller still takes
    ; the original 3E1A lookup even when a game session exists.
    mov r0,sp
    mov a,@r0
    cjne a,#>after_power,stock
    dec r0
    mov a,@r0
    cjne a,#<after_power,stock
    dec r0
    mov a,@r0
    push acc
    mov dptr,#0x2d26
    movx a,@dptr
    mov r7,#1               ; bit 0 = sampled output at playback setup
    jb acc.7,sampled
    mov r7,#3               ; bit 1 = speaker unmuted
sampled:
    lcall status_or
    ; Reuse v37's resource-10 lookup and runtime flash-base adjustment.
    pop acc
    push acc
    mov dptr,#0x7e8f
    lcall 0x7a32
    pop acc
    ret
stock:
    ljmp 0x3e1a

; The original 7A32 expects DPTR=7E8F. Its final jump is replaced below.
.org 0x7a6a
    ljmp clip_size
.org 0x7b00
clip_size:
    mov r0,sp
    dec r0
    dec r0
    mov a,@r0
    cjne a,#2,try_item
    mov r3,#0x18            ; immediately after 6 KiB pistol
    mov r2,#0x80            ; door length, 32 KiB
    sjmp adjust
try_item:
    cjne a,#3,play
    mov r3,#0x98            ; after pistol and door
    mov r2,#0x18            ; item length, 6 KiB
adjust:
    mov dptr,#0x7e91
    lcall 0xe845
    mov a,r6
    add a,r3
    mov r6,a
    mov a,r5
    addc a,#0
    mov r5,a
    mov a,r4
    addc a,#0
    mov r4,a
    mov dptr,#0x7e91
    lcall 0xe937
    mov dptr,#0x7e97
    mov a,r2
    movx @dptr,a
play:
    lcall 0x3e5d
    ; The stock loop resets the cursor before start and advances it only
    ; after a DSP refill and the return from the first flash DMA.
    mov dptr,#0x7e87
    mov r0,#4
cursor:
    movx a,@dptr
    jnz transferred
    inc dptr
    djnz r0,cursor
    ret
transferred:
    mov r7,#4
    sjmp status_or

; Single status byte in Doom's private inter-surface padding, next to the
; v37 GOP snapshot. Access only while the matching snapshot owns the page.
status_set:
    mov r5,#0
    sjmp status
status_or:
    mov r5,#0xff
status:
    push ie
    clr ea
    mov dptr,#0x2bcc
    movx a,@dptr
    push acc
    mov a,#0x10
    movx @dptr,a
    inc dptr
    movx a,@dptr
    push acc
    mov a,#0x2c
    movx @dptr,a
    mov dptr,#0xfd40
    movx a,@dptr
    cjne a,#0x45,restore_page
    inc dptr
    movx a,@dptr
    cjne a,#0x54,restore_page
    inc dptr
    movx a,@dptr
    cjne a,#0x37,restore_page
    mov dptr,#0xfd54
    movx a,@dptr
    anl a,r5
    orl a,r7
    movx @dptr,a
restore_page:
    mov dptr,#0x2bcd
    pop acc
    movx @dptr,a
    dec dpl
    pop acc
    movx @dptr,a
    pop ie
    ret
