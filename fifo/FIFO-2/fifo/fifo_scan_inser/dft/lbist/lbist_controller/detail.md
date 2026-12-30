# Pattern timing

For a chain of length L and a nonzero count N, the controller uses N × L load edges, N capture edges and L final unload edges. The first L incoming scan outputs are discarded. The next N × L bits contribute to the signature.

For N equal to zero the controller visits INIT, COMPARE and DONE without enabling either the PRPG or the MISR. The reference configuration reports a mismatch because the cleared signature is zero.

The clock-domain handshake adds latency before launch and after completion. Read the done bit instead of assuming a fixed number of TCK periods.
