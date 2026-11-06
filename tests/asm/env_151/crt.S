// Startup code for riscv-tests/benchmarks, replacing benchmarks/common/crt.S.
// main's return value is reported with the same pass/fail convention as the
// ISA tests: 0 passes, anything else fails with that value as the test number.

#include "riscv_test.h"

RVTEST_RV32U
RVTEST_CODE_BEGIN
        li      sp, 0x80000
        call    main
        beqz    a0, pass
        mv      TESTNUM, a0
        RVTEST_FAIL
pass:
        RVTEST_PASS
RVTEST_CODE_END
