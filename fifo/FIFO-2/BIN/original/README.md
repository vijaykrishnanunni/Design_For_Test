# Original build evidence

The paths here refer to a pristine extraction of the submitted archive in a temporary directory named `original`. The diagnostic excerpts come from that extraction.

| Log | Experiment |
| --- | --- |
| all.log | Icarus elaboration of all 18 Verilog files with top dft_top |
| sub.log | Same command with fifo_no_scan.v excluded, exposing the missing CDC module |
| fifo_no_scan.log | Verilator circular-logic diagnostic on the standalone original FIFO |
| asy_fifo_scan.log | Yosys structural check on the original scan FIFO and its dependencies |
| controller.log | Icarus simulation counting positive edges with prpg_enable high for requests 0 to 4 |

The corrected runs are in the sibling lint, rtl, synthesis and gate directories.
