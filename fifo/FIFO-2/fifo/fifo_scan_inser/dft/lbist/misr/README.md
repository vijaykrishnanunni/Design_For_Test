# Serial response compaction

The module accepts one response bit per enabled clock. A synchronous clear has priority over enable. With the default parameters the next signature is the old signature shifted left by one, XORed with the response bit in bit zero and with 0xB401 when the previous high bit was one. The result is truncated to 16 bits. Bit zero always includes feedback.

The controller clears the signature before each run. The integrated test discards the first load and includes the final unload. See [the reference sequence](../README.md).
