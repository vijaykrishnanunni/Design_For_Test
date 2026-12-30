# JTAG interface

The TAP has 16 states. TMS and TDI are sampled on rising TCK edges. The active IR and control word update on falling edges in their update states. TDO changes on falling edges and drives zero outside the shift states. Assert active-low TRST or clock at least five rising edges with TMS high to return to Test-Logic-Reset. The default instruction is IDCODE. TMS reset restores the instruction. TRST also resets the command registers.

## Instructions at the default four-bit IR width

| Opcode | Selected path | Shift length |
| --- | --- | --- |
| 0x1 | IDCODE | 32 bits, default 0x1234ABCD |
| 0x2 | Write scan | 20 bits |
| 0x3 | Read scan | 36 bits |
| 0x4 | LBIST control | 34 bits |
| 0x5 | LBIST status | 20 bits |
| 0xF and unused instructions | BYPASS | 1 bit |

IR, IDCODE, control and status shift least significant bit first. For the physical scan chains, the last cell shifts out first. The tester must pulse the selected FIFO clock for each bit as described in [scan operation](../scan/README.md).

## Default control register

| Bits | Meaning |
| --- | --- |
| 33 | Reserved, write zero |
| 32 down to 17 | 16-bit LFSR seed. A zero seed loads 0xACE1 |
| 16 down to 1 | Number of patterns |
| 0 | Write one to launch. This strobe reads back as zero |

After Update-DR, clock through the next rising TCK edge to launch the request. Writes during a pending run may update the visible configuration, but the pending command retains its original seed and count. A second start during busy is ignored.

## Default status register

| Bits | Meaning |
| --- | --- |
| 19 | Fail |
| 18 | Pass |
| 17 | Done |
| 16 | Busy, from command acceptance through return of the result |
| 15 down to 0 | Final signature |

Use instruction 0x5 to poll. The capture is a snapshot. Repeat Capture-DR and Shift-DR until bit 17 is one, then inspect bits 19 and 18. The default passing status is 0x69DE8. A TCK pause cannot erase the completion event. After restarting TCK, allow the event to cross back and capture status again.

The control length is PATTERN_COUNT_WIDTH + 18. Status length is MISR_WIDTH + 4. The 16-bit seed width is independent of the signature width. Use IR_WIDTH of at least four for the documented opcodes.
