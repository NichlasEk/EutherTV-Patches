; Bank 46. Window 4 belongs to GOP1, whose global register bank is 3.
; Both entry points run under Samsung's GOP guard.
.area DOOM_PANEL (ABS,CODE)
.org 0x7748
    ljmp geometry
    nop
.org 0x5de3
    lcall release

.org 0x7900
geometry:
    mov dptr,#0x7ad4
    movx a,@dptr
    cjne a,#4,small
    ; Only the two v36 game slots own the padding used for the snapshot.
    mov dptr,#0x696a
    movx a,@dptr
    cjne a,#0xf0,small
    inc dptr
    movx a,@dptr
    cjne a,#0x18,small
    inc dptr
    movx a,@dptr
    cjne a,#0xbf,other_slot
    sjmp upper
other_slot:
    cjne a,#0xc1,small
upper:
    inc dptr
    movx a,@dptr
    cjne a,#2,small
    mov dptr,#0xe1d5
    movx a,@dptr
    cjne a,#0xdc,try_retry
    sjmp game
try_retry:
    cjne a,#0xdd,try_play
    sjmp game
try_play:
    cjne a,#0xd4,small
game:
    lcall enter
    lcall signature
    jnz first
    ; A warm reset can retain DRAM after the GOP has returned to its stock
    ; scale. A fresh game then needs a new snapshot of the current TV timing.
    mov dptr,#0x1f6b
    movx a,@dptr
    cjne a,#5,first
    sjmp already
first:
    ; Avoid changing the scale of another visible window on this plane.
    mov dptr,#0x1ffe
    movx a,@dptr
    inc a
    movx @dptr,a
    mov dptr,#0x1f40
    movx a,@dptr
    anl a,#1
    mov r6,a
    mov dptr,#0x1ffe
    movx a,@dptr
    dec a
    movx @dptr,a
    mov a,r6
    jnz shared
    lcall save_scale
    jnz shared
already:
    lcall leave
    ; Visible source rectangle on the scaled plane begins at (0,0).
    mov dptr,#0x7ad5
    lcall 0xe943
    .db 0,0,0,200
    mov dptr,#0x7ad9
    lcall 0xe943
    .db 0,0,1,64
    mov r0,#8
    ljmp 0x76a9
shared:
    lcall leave
small:
    mov r0,#0xd5
    mov r6,#0
    ljmp 0x774c

release:
    mov dptr,#0x7b16
    movx a,@dptr
    cjne a,#4,stock
    mov dptr,#0xe7d2
    movx a,@dptr
    cjne a,#4,stock
    mov dptr,#0xe1d5
    movx a,@dptr
    cjne a,#0xd4,closing
    sjmp owned
closing:
    cjne a,#0xd5,starting
    sjmp owned
starting:
    cjne a,#0xdc,retrying
    sjmp owned
retrying:
    cjne a,#0xdd,stock
owned:
    lcall enter
    lcall signature
    jnz leave_release
    mov r0,#0
restore_byte:
    lcall regptr
    mov r1,dpl
    lcall savedptr
    movx a,@dptr
    mov dph,#0x1f
    mov dpl,r1
    movx @dptr,a
    inc r0
    cjne r0,#16,restore_byte
    mov dptr,#0xfd40
    clr a
    movx @dptr,a
leave_release:
    lcall leave
stock:
    mov dptr,#0x7b16
    ret

; Preserve IE and both aperture selectors across the short register copy.
; Page 0x2c10, offset 0xd40 lies between the two private surfaces.
enter:
    mov r7,ie
    clr ea
    mov dptr,#0x2bcc
    movx a,@dptr
    mov r2,a
    inc dptr
    movx a,@dptr
    mov r3,a
    mov a,#0x2c
    movx @dptr,a
    dec dpl
    mov a,#0x10
    movx @dptr,a
    mov dptr,#0x1ffe
    movx a,@dptr
    mov r4,a
    anl a,#0xf8
    orl a,#3
    movx @dptr,a
    ret
leave:
    mov dptr,#0x1ffe
    mov a,r4
    movx @dptr,a
    mov dptr,#0x2bcd
    mov a,r3
    movx @dptr,a
    dec dpl
    mov a,r2
    movx @dptr,a
    mov ie,r7
    ret
signature:
    mov dptr,#0xfd40
    movx a,@dptr
    cjne a,#0x45,bad
    inc dptr
    movx a,@dptr
    cjne a,#0x54,bad
    inc dptr
    movx a,@dptr
    xrl a,#0x37
    ret
bad:
    mov a,#1
    ret

regptr:
    mov dptr,#offsets
    mov a,r0
    movc a,@a+dptr
    mov dpl,a
    mov dph,#0x1f
    ret
savedptr:
    mov a,r0
    add a,#0x44
    mov dpl,a
    mov dph,#0xfd
    ret
save_scale:
    mov r0,#0
save_byte:
    lcall regptr
    movx a,@dptr
    mov r6,a
    lcall savedptr
    mov a,r6
    movx @dptr,a
    inc r0
    cjne r0,#16,save_byte
    ; Read the snapshot back before altering any GOP register.
    mov r0,#0
verify_byte:
    lcall regptr
    movx a,@dptr
    mov r6,a
    lcall savedptr
    movx a,@dptr
    xrl a,r6
    jnz save_failed
    inc r0
    cjne r0,#16,verify_byte
    mov dptr,#0xfd40
    mov a,#0x45
    movx @dptr,a
    inc dptr
    mov a,#0x54
    movx @dptr,a
    inc dptr
    mov a,#0x37
    movx @dptr,a
    lcall signature
    jnz save_failed
    mov r0,#0
write_byte:
    mov dptr,#values
    mov a,r0
    movc a,@a+dptr
    mov r6,a
    lcall regptr
    ; Preserve upper RDMA bits and Samsung's panel timing origin.
    cjne r0,#1,position
    movx a,@dptr
    anl a,#0xf8
    mov r6,a
position:
    cjne r0,#6,high_pos
    movx a,@dptr
    add a,#171
    mov r6,a
    clr a
    rlc a
    mov r5,a
high_pos:
    cjne r0,#7,write
    movx a,@dptr
    add a,r5
    mov r6,a
write:
    mov a,r6
    movx @dptr,a
    inc r0
    cjne r0,#16,write_byte
    clr a
save_failed:
    ret
; Samsung 46:42e5 programs (width+3)/2 and width/2+1, in that order.
; Preserve vertical timing origin. Horizontal and vertical initial phase = 0.
offsets:
    .db 0x1c,0x1d,0x60,0x61,0x62,0x63,0x64,0x65
    .db 0x6a,0x6b,0x6c,0x6d,0x70,0x71,0x72,0x73
values:
    .db 161,0,161,0,200,0,0,0,0,5,0x2b,4,0,0,0,0
