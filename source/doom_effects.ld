sound_count = 0x2a6920;
original_start = 0x21dffc;
mailbox_ready = 0x1e028c;
trace_send = 0x23703c;
et_board_send = 0x1e018c;
et_melody_sender = 0x2e128c;
heap_claim = 0x297d40;
strcmp = 0x22496c;
memset = 0x224878;
SECTIONS {
 . = 0x236000;
 .effects : {
   *(.text*) *(.rodata*) *(.data*) *(.bss*) *(COMMON)
   BYTE(0)
 }
 ASSERT(. <= 0x237000, "sound module overlaps play trace")
}
