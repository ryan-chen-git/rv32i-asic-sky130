// Startup code for riscv-tests/benchmarks, replacing benchmarks/common/crt.S.
// main's return value is reported with the same pass/fail convention as the
// ISA tests: 0 passes, anything else fails with that value as the test number.

#include "riscv_test.h"

RVTEST_RV32U
RVTEST_CODE_BEGIN
        // Gate-level registers start as X; zero them
        .irp    r, 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31
        li      x\r, 0
        .endr
        li      sp, 0x80000
        call    main
        beqz    a0, pass
        mv      TESTNUM, a0
        RVTEST_FAIL
pass:
        RVTEST_PASS
RVTEST_CODE_END
