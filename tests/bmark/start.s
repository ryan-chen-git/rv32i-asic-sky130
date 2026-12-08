.section    .start
.global     _start

_start:
    # Gate-level registers start as X; zero them
    .irp    r, 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31
    li      x\r, 0
    .endr
    li      sp, 0x80000
    jal     main
