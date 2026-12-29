# Simulation tests

Self-checking Icarus Verilog testbenches for the gateware in `../../gateware`.

| Testbench | Covers |
|-----------|--------|
| `tb_spi_slave.v` | `spi_slave` 8-bit and 32-bit words: RX data, TX data on MISO, CS framing |
| `tb_spi_wb_bridge.v` | `simple_spi_wb_bridge`: 4-byte write and read to a Wishbone slave model, 16-bit address |

## Run

```
python run_all_sims.py
```

Needs Icarus Verilog (`iverilog`, `vvp`). The runner looks in `OSS_CAD_SUITE`, then `PATH`, then `C:/oss-cad-suite`.
A testbench passes when it prints `PASS` and no `ERROR`, `FAIL` or `TIMEOUT` line. The runner exits non-zero on any failure.

The SPI master in the testbenches runs at 1 MHz against a 27 MHz system clock and reads MISO after the falling edge (SPI mode 1, the slave's documented use). It also logs a NOTE with what a strict mode-0 read would see.
