# Write-domain logic self-test

The integrated top uses the write scan chain and its actual serial output. The standalone lbist_top also supports direct single-bit responses with SCAN_LENGTH set to zero. The internal PRPG always has 16 bits. The FIFO data input uses the low bits for a smaller word or zero extension for a wider word.

## Run the reference test

1. Stop functional traffic and reset both FIFO domains. Release both resets and TRST. Keep both user enables low. The read pointer must remain at zero. Keep wr_clk running.
2. Select JTAG instruction 0x4. Shift the 34-bit command `{1'b0, 16'hACE1, 16'd32, 1'b1}` least significant bit first. Enter Update-DR and continue to Idle.
3. Select instruction 0x5. Read the 20-bit status until done is set. For the default parameters expect status 0x69DE8, including signature 0x9DE8.
4. Read the result before resetting. Reset both FIFO domains again before returning to normal traffic. Capture edges can write the RAM and test data must be discarded.

## What gets tested

One pattern loads 20 PRPG bits into the default write chain, then captures functional next state on one write edge. Every subsequent load shifts out the previous response. The final unload shifts in zeros. Initial chain data is ignored. For 32 patterns the MISR consumes 640 response bits, with 32 functional captures and 20 extra shift clocks for the last unload.

This sequence observes write-pointer and synchronization logic. It does not measure memory fault coverage or compact read-chain data. Both scan chains have independent external tests.

## Change the reference

From the project root run the independent bit-vector model with the intended parameters.

```sh
python3 scripts/reference.py --patterns 32 --seed 0xACE1 --addr-width 4 --width 16 --poly 0xB400
```

The model reconstructs binary and Gray pointer state, calculates the functional capture, and compacts the outgoing bits. Override GOLDEN_SIG when synthesizing a different reference configuration. The expected value is fixed in hardware and is independent of the live response. The default feedback logic injects bit zero explicitly, giving an effective shift-and-XOR mask of 0xB401.
