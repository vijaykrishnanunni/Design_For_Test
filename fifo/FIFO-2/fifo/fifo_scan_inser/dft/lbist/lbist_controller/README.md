# LBIST controller

The controller latches the requested pattern count on acceptance. A zero count skips the run and compares a cleared signature. A held request cannot retrigger the controller while it remains high.

| State | Action |
| --- | --- |
| IDLE | Accept a new command |
| INIT | Load the captured seed and clear the MISR |
| RUN | Advance the PRPG. In scan mode load a chain, compacting a previous response when available |
| CAPTURE | In scan mode apply one functional write edge and decrement the pattern count |
| UNLOAD | In scan mode compact the last captured response while shifting in zeros |
| COMPARE | Evaluate the final signature |
| DONE | Assert the controller completion flag until the request is low |

With SCAN_LENGTH zero, RUN enables the PRPG and MISR once per pattern and goes directly to COMPARE after the final sample. The standalone controller's DONE state is distinct from the held result at lbist_top. The top holds pass, fail and done until the next accepted command or reset.

See [the integrated test procedure](../README.md) and [controller timing](detail.md).
