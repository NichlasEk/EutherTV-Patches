; Replace the phase prefix on the D6 gameplay line with the last MCU result.
.area EFFECT_LABEL (ABS,CODE)
.org 0x7d02
    ljmp label
.org 0x7e00
label:
    mov a,#'A
    lcall 0x7d4b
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
    mov r6,#0
    mov dptr,#0xfd40
    movx a,@dptr
    cjne a,#0x45,restore
    inc dptr
    movx a,@dptr
    cjne a,#0x54,restore
    inc dptr
    movx a,@dptr
    cjne a,#0x37,restore
    mov dptr,#0xfd54
    movx a,@dptr
    mov r6,a
restore:
    mov dptr,#0x2bcd
    pop acc
    movx @dptr,a
    dec dpl
    pop acc
    movx @dptr,a
    pop ie
    mov a,r6
    lcall 0x7d3d
    ljmp 0x7d19
