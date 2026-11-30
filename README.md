# Sequential VHDL Search Core and Shift-Add Multiplier

Two small FSM-based VHDL designs: a sequential search over a fixed 16 x 8-bit
table (`searchx`) and an unsigned 8 x 8 iterative shift-add multiplier
(`mult_shift_add`), each with a Terasic DE1 (Cyclone II) wrapper. Self-checking
testbenches verify their latency and protocol, and cover all 65,536 operand
pairs of the multiplier.

## Authorship

`rtl/mult_shift_add.vhd` was authored by Omar and is published with
permission. `rtl/searchx.vhd`, the verification testbenches, the DE1 wrappers
and the documentation are by Mehdi Bouama. See [NOTICE](NOTICE).

## Verification status

| Item | Level | Status for this revision |
| --- | --- | --- |
| Testbenches (`tb/`) | simulation | included; the ModelSim runner has not been executed |
| Quartus II compilation | synthesis, fitting | not run |
| Timing analysis | static timing | 50 MHz clock constraint only; no timing report, no Fmax claim |
| Terasic DE1 | board | not tested |

Earlier builds of both cores ran on a DE1 board (author statement, no capture
published). They do not validate this revision: the multiplier build used a
different wrapper, and the search core version predates the capture of
`Xinput` at transaction start.

## Common design principles

- FSM-controlled sequential processing: idle state, working state, `DONE`.
- Deterministic latency, counted in clock edges.
- Inputs captured when a transaction is accepted, so later input changes do not
  affect it.
- Asynchronous active-low reset.
- Result held in `DONE` until the request is released.

## `searchx`: sequential search core

Source: [`rtl/searchx.vhd`](rtl/searchx.vhd)

| Port | Direction | Width | Meaning |
| --- | --- | ---: | --- |
| `clk` | in | 1 | clock |
| `reset` | in | 1 | asynchronous, active-low reset |
| `debut` | in | 1 | transaction request (start) |
| `Xinput` | in | 8 | value to search for |
| `index` | out | 4 | position of the match, valid when `non_exist = '0'` |
| `fini` | out | 1 | transaction complete |
| `non_exist` | out | 1 | `'1'` if the value is not in the table |

```text
            debut = '1'                 match, or index 15 reached
  +------+  capture Xinput   +--------+                             +------+
  | IDLE |------------------>| SEARCH |---------------------------->| DONE |
  +------+                   +--------+                             +------+
     ^                       one entry per edge                        |
     +-----------------------------------------------------------------+
                                  debut = '0'
```

Table contents, index 0 to 15:
`10 22 35 48 59 6A 7B 8C 9D AE BF C1 D2 E3 F4 55` (hexadecimal, all distinct).

**Latency**, counted from the acceptance edge (the edge on which the FSM is in
`IDLE` and samples `debut = '1'`):

| Case | `fini` rises after |
| --- | --- |
| value at index `k` | `k + 1` comparison edges |
| value absent | 16 comparison edges, with `non_exist = '1'` |

`DONE` holds the outputs while `debut` stays high. On the edge that samples
`debut = '0'`, `fini` and `non_exist` fall; `index` keeps its value until the
following `IDLE` edge clears it.

## `mult_shift_add`: 8 x 8 shift-add multiplier

Source: [`rtl/mult_shift_add.vhd`](rtl/mult_shift_add.vhd)

| Port | Direction | Width | Meaning |
| --- | --- | ---: | --- |
| `clk` | in | 1 | clock |
| `reset` | in | 1 | asynchronous, active-low reset |
| `start` | in | 1 | transaction request |
| `A_in` | in | 8 | unsigned multiplicand |
| `B_in` | in | 8 | unsigned multiplier |
| `R_out` | out | 16 | unsigned product |
| `fin` | out | 1 | transaction complete |

```text
            start = '1'                       8th iteration
  +------+  capture A_in, B_in  +------+                          +------+
  | IDLE |--------------------->| CALC |------------------------->| DONE |
  +------+                      +------+                          +------+
     ^                          one iteration per edge               |
     +---------------------------------------------------------------+
                                   start = '0'
```

Each `CALC` edge adds the captured A to the high half of the partial product
when the current multiplier bit is `'1'`, then shifts carry, high half and low
half right by one bit, and shifts the multiplier right by one bit.

**Latency:** exactly 8 `CALC` edges after the acceptance edge; `fin` and the
final `R_out` appear on the 8th. `DONE` holds `fin` and `R_out` while `start`
stays high, and `R_out` keeps the product after the return to `IDLE`. With a
one-cycle `start` pulse, a new transaction can be accepted every 10 edges.

## Verification

Both testbenches check outputs with VHDL assertions of severity `error`.

### `tb_searchx`

- Asynchronous reset behavior.
- All 16 table positions with their exact latency.
- Four absent values (`00`, `21`, `54`, `FF`) with the 16-comparison latency.
- One-cycle `debut` pulses, and a held `debut` that keeps the result without
  relaunching.
- Restart after `debut` is released, without a new reset.
- Asynchronous reset during `SEARCH`.
- Capture timing: `Xinput` changes to another table value just after the
  acceptance edge, and the search must still finish on the captured value.

### `tb_mult_shift_add`

- Asynchronous reset behavior and directed products.
- Exact 8-iteration latency and the `start` / `DONE` protocol.
- Operand capture on the acceptance edge.
- A `start` pulse during `CALC` is ignored.
- Asynchronous reset during `CALC`, followed by a new product.
- Exhaustive sweep of all 256 x 256 = 65,536 operand pairs.

### Running the tests with ModelSim

Requirement: ModelSim with `vsim` on the `PATH`. From the repository root:

```sh
vsim -c -do sim/modelsim/run_tests.do
```

The script rebuilds the local `work` library, compiles both cores, both
testbenches and both DE1 wrappers with `vcom -93`, then runs `tb_searchx` and
`tb_mult_shift_add`. A test stops and is reported `[FAIL]` at the first
assertion of severity `error` or higher. The exit code is 0 only when both
tests pass. The wrappers are compiled but not simulated.

Compile in VHDL-93 mode: the testbenches use `context` as an identifier, which
is a reserved word in VHDL-2008.

## FPGA integration: Terasic DE1

| Item | Value |
| --- | --- |
| Board | Terasic DE1 |
| FPGA | Altera Cyclone II `EP2C20F484C7` |
| Tool | Quartus II (project files record version 13.0, Service Pack 1) |
| Clock | `CLOCK_50`, 20 ns constraint in each `.sdc` |

Each design has its own Quartus project that instantiates one core through a
thin wrapper. Unused pins are reserved as tri-stated inputs.

### Search: [`fpga/de1/search/`](fpga/de1/search/)

| Board signal | Function |
| --- | --- |
| `SW[7:0]` | search value |
| `SW9` | `debut` |
| `KEY0` | active-low reset |
| `LEDR[3:0]` | result index |
| `LEDG[0]` | `fini` |
| `LEDG[1]` | `non_exist` |

### Multiplier: [`fpga/de1/multiplier/`](fpga/de1/multiplier/)

| Board signal | Function |
| --- | --- |
| `SW[7:0]` | operand data |
| `SW[8]` | operand select: A (`0`) or B (`1`) |
| `SW[9]` | `start` |
| `KEY0` | active-low reset |
| `LEDG0` | `fin` |
| `LEDR[9:0]` | mirrors the switches |
| `HEX0` to `HEX3` | 16-bit product, hexadecimal, `HEX0` least significant |

While `SW[9]` is low, the operand selected by `SW[8]` loads from `SW[7:0]` on
every clock edge. Set A, set B, then raise `SW[9]` to start the multiplication.

To compile, open the `.qpf` file in Quartus II with Cyclone II device support,
or run from the project directory:

```sh
quartus_sh --flow compile search_de1
```

Use `multiplier_de1` in `fpga/de1/multiplier/`.

## Repository structure

```text
rtl/                   searchx and mult_shift_add
tb/                    self-checking testbenches
sim/modelsim/          run_tests.do: ModelSim regression runner
fpga/de1/search/       DE1 wrapper and Quartus project for searchx
fpga/de1/multiplier/   DE1 wrapper and Quartus project for mult_shift_add
```

## Limitations

- **ModelSim and Quartus II runs pending.** Neither the ModelSim runner nor the
  Quartus II compilation has been executed on this revision. Both need a
  workstation with these tools.
- **Fixed sizes.** The multiplier is unsigned 8 x 8; the search table is a
  16-entry constant.
- **No pipeline or bus interface.** One transaction completes before the next
  one is accepted.
- **Unsynchronized board inputs.** The wrappers have no synchronizer or
  debounce logic on switches or `KEY0`; metastability is not addressed.
- **Partial timing constraints.** Only the clock is constrained; there are no
  input or output delay constraints.

## Licensing

The [MIT License](LICENSE) covers only the contributions of Mehdi Bouama:
`rtl/searchx.vhd`, the testbenches, the DE1 wrappers and constraints, the
ModelSim script and the documentation. `rtl/mult_shift_add.vhd` is not covered
by it. Quartus project files remain subject to Intel/Altera terms, and
vendor-derived Terasic material is excluded. See [NOTICE](NOTICE).
