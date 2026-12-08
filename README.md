<div align="center">

# ⏱️ All-Digital Phase-Locked Loop (ADPLL)

**A fractional-N frequency synthesizer designed entirely from digital logic in Verilog**

Phase-frequency detector + time-to-digital converter · adder-only PI loop filter · ring-oscillator DCO · programmable divider · MASH 1-1-1 ΔΣ modulator

![HDL](https://img.shields.io/badge/HDL-Verilog-informational)
![Tool](https://img.shields.io/badge/Vivado-xsim%20%7C%20synthesis-orange)
![FPGA](https://img.shields.io/badge/target-Kintex--7%20xc7k70t-red)
![Analysis](https://img.shields.io/badge/analysis-Python%20%7C%20NumPy%20%7C%20SciPy-blue)
![Team](https://img.shields.io/badge/team-ELEC__006-lightgrey)

**10 MHz → 200 MHz (integer-N) · 10 MHz → 202.5 MHz (fractional-N) · 100 MHz → 2 GHz**

</div>

---

## Contents

1. [Highlights](#highlights)
2. [What is an ADPLL?](#what-is-an-adpll)
3. [System architecture](#system-architecture)
4. [Block-by-block design](#block-by-block-design)
   - [Phase-frequency detector (PFD)](#1-phase-frequency-detector-pfd)
   - [Time-to-digital converter (TDC)](#2-time-to-digital-converter-tdc)
   - [PI loop filter](#3-pi-loop-filter)
   - [Digitally controlled oscillator (DCO)](#4-digitally-controlled-oscillator-dco)
   - [Programmable frequency divider](#5-programmable-frequency-divider)
   - [Fractional-N: MASH 1-1-1 ΔΣ modulator](#6-fractional-n-mash-1-1-1-δσ-modulator)
   - [Clock-domain-crossing async FIFO](#7-clock-domain-crossing-async-fifo)
5. [Results](#results)
6. [Optimizations](#optimizations)
7. [Bonus features](#bonus-features)
8. [Repository layout](#repository-layout)
9. [How to run](#how-to-run)
10. [Notes on this snapshot](#notes-on-this-snapshot)
11. [Credits](#credits)

---

## Highlights

| | |
|---|---|
| 🎯 **Locks** a 10 MHz reference to **200 MHz** and **202.5 MHz**; the average output period is within **0.01 %** of target |
| 🧮 **No `*` operator anywhere**: the loop filter's multipliers are shift-and-add, built from ripple-carry full adders |
| 🛡️ **Saturating arithmetic**: every adder and multiplier in the PI controller detects overflow and clamps to ±full scale |
| 📏 **1024-cell delay-line TDC** turning PFD pulse width into a digital phase error (50 ps/LSB measured in the slides) |
| 🔁 **511-stage ring oscillator** whose loop length is selected by a 16-bit digital control word: no analog tuning voltage |
| 〰️ **3rd-order MASH 1-1-1** noise shaping (60 dB/decade) for fractional-N synthesis with far fewer spurs than a 1st-order accumulator |
| 🔀 **Clock-domain-crossing FIFO** (256 × 8, Gray-code pointers, 2-flop synchronizers) moves data between the 10/100 MHz reference domain and the GHz DCO domain, and stays blocked until the PLL reports lock |
| ⚡ **Synthesized for Kintex-7**: timing met (WNS +5.92 ns), estimated power cut from **0.169 W → 0.099 W** after optimization |

---

## What is an ADPLL?

A **phase-locked loop** multiplies a clean, low-frequency reference clock up to a high-frequency output clock and keeps the two in a fixed phase relationship. A classic PLL is analog: a charge pump, an RC loop filter and a voltage-controlled oscillator.

An **all-digital PLL** replaces each analog block with a digital equivalent:

| Analog PLL | → | This ADPLL |
|---|---|---|
| Phase detector + charge pump | → | **PFD + time-to-digital converter** (phase error as a number) |
| RC loop filter | → | **Digital PI controller** (adders and registers) |
| Voltage-controlled oscillator | → | **Digitally controlled oscillator** (tap-selectable ring oscillator) |
| Divider | → | **Programmable integer-N divider + ΔΣ modulator** |

When locked:

$$f_{out} = N_{avg}\cdot f_{ref}, \qquad N_{avg} = N_{int} + \frac{\text{fracN}}{2^{11}}$$

With `N_int = 20` and `f_ref = 10 MHz`, `fracN = 0` gives **200 MHz** and `fracN = 512` (0.25) gives **202.5 MHz**.

---

## System architecture

```mermaid
flowchart LR
    REF(["clk_ref<br/>10 MHz"]) --> PFD
    subgraph DET["Phase detection"]
        PFD["PFD<br/>up / down / lead-lag flag"] --> TDC["TDC<br/>1024-cell delay line<br/>→ thermometer → binary"]
    end
    TDC -- "11-bit error<br/>{flag, magnitude}" --> PI
    subgraph FILT["Loop filter"]
        PI["PI controller<br/>Kp·e + Ki·Σe<br/>saturating, adder-only"]
    end
    PI -- "16-bit DWC" --> DCO
    subgraph OSC["Oscillator"]
        DCO["Ring-oscillator DCO<br/>511 stages, tap select"]
    end
    DCO --> OUT(["clk_adpll<br/>200 / 202.5 MHz"])
    DCO --> DIV
    subgraph FB["Feedback"]
        DIV["Integer-N divider<br/>÷ (20 + Δ)"]
        MASH["MASH 1-1-1 ΔΣ<br/>Δ ∈ [-3, +4]"]
        MASH --> DIV
    end
    FRAC(["fracN (11-bit)"]) --> MASH
    DIV -- "clk_fdbck ≈ 10 MHz" --> PFD
    DIV -. "clocks" .-> MASH
    subgraph CDC["Clock-domain crossing"]
        FIFO["Async FIFO 256×8<br/>Gray pointers + 2-FF sync<br/>gated by lock"]
    end
    REF -. "wclk" .-> FIFO
    DCO -. "rclk" .-> FIFO
```

Top level: [`rtl/top/top_module.v`](rtl/top/top_module.v). The PFD, TDC and PI controller are grouped in [`Par_1_and_PIC.v`](rtl/top/Par_1_and_PIC.v). The async FIFO ([`rtl/cdc_fifo/`](rtl/cdc_fifo/)) is a separate block placed alongside the ADPLL to carry data between the two clock domains.

---

## Block-by-block design

### 1. Phase-frequency detector (PFD)

> [`rtl/pfd_tdc/PFD.v`](rtl/pfd_tdc/PFD.v)

The classic two-flip-flop tri-state PFD. `clk_ref` sets **UP**, `clk_fdbck` sets **DOWN**, and an AND gate (78 ps delay) resets both once both are high. The pulse width of `UP | DOWN` equals the phase difference. A **lead/lag flag** records which edge came first and is synchronized on the falling edge of `UP | DOWN` (`capture_clear`), so the sign is stable when the TDC samples.

<p align="center">
  <img src="docs/images/pfd_circuit.png" height="220" alt="PFD circuit"/>
  <img src="docs/images/pfd_schematic.png" height="220" alt="PFD synthesized schematic"/>
</p>

### 2. Time-to-digital converter (TDC)

> [`TDC.v`](rtl/pfd_tdc/TDC.v) · [`TDC_cell.v`](rtl/pfd_tdc/TDC_cell.v) · [`Therm_to_Digital.v`](rtl/pfd_tdc/Therm_to_Digital.v)

The `UP | DOWN` pulse travels down a chain of **1024 delay cells**. Each cell is two inverters plus a flip-flop. When the pulse ends (`capture_clear` rises), every flip-flop samples its tap at once. The result is a **thermometer code** `111…1100…0`, where the number of 1s is the pulse width in cell delays. A thermometer-to-binary converter counts the leading 1s to give a 10-bit magnitude, and the PFD flag supplies the sign.

<p align="center">
  <img src="docs/images/tdc_delay_line.png" width="49%" alt="TDC delay line"/>
  <img src="docs/images/tdc_cell.png" width="49%" alt="TDC cell"/>
</p>

**Verification:** a 3 ns phase offset produced `data_out = 60`, so 60 × 50 ps = 3.0 ns ✔

<p align="center"><img src="docs/images/pfd_tdc_sim_3ns.png" width="85%" alt="PFD+TDC simulation, 3 ns = 60 LSB"/></p>

### 3. PI loop filter

> [`rtl/loop_filter/PIC.v`](rtl/loop_filter/PIC.v) · [`rtl/common/full_adder.v`](rtl/common/full_adder.v)

The loop filter computes

$$\text{DWC}[n] = K_p\,e[n] + K_i \sum_{k\le n} e[k]$$

using **only full adders, AND gates and registers**:

| Stage | How it is built |
|---|---|
| **Format conversion** | 11-bit sign-magnitude TDC output → two's complement (XOR + add-1 through a ripple-carry adder) → sign-extended to 16 bits |
| **Integrator** | 16-bit ripple-carry adder + register clocked by `clk_ref` |
| **Multipliers** | Shift-and-add: each bit of the 4-bit gain `K` gates a shifted copy of the input into an adder chain; the result is scaled by `2^-K_float`. With `K_float = 2`, **K = code / 4** (e.g. `1010` → 2.5) |
| **Gains (this build)** | `Kp = 4'b0111` → **1.75**, `Ki = 4'b0011` → **0.75** |
| **Saturation** | Every adder and shifter has overflow detection (carry-in ⊕ carry-out of the MSB); on overflow the value clamps to max/min instead of wrapping |
| **Output** | Signed result → offset-binary 16-bit DWC (MSB inverted), so `32768` = DCO centre frequency |

<p align="center"><img src="docs/images/multiplier_schematic.png" width="90%" alt="Shift-and-add multiplier"/></p>

<details>
<summary><b>📈 Loop-filter simulations</b> (multiplier, step response, overflow and underflow saturation)</summary>

| | |
|---|---|
| Multiplier, K = 2.5 | <img src="docs/images/multiplier_sim_k2_5.png" width="600"/> |
| Multiplier, fractional part truncated | <img src="docs/images/multiplier_sim_k3_25.png" width="400"/> |
| Step error = −6, Kp = Ki = 1 | <img src="docs/images/pic_step_response.png" width="600"/> |
| Overflow → clamps to max | <img src="docs/images/pic_overflow.png" width="600"/> |
| Underflow → clamps to min | <img src="docs/images/pic_underflow.png" width="600"/> |

<img src="docs/images/pic_schematic.png" width="100%" alt="PI controller schematic"/>
</details>

### 4. Digitally controlled oscillator (DCO)

> [`rtl/dco/ring_osc.v`](rtl/dco/ring_osc.v) · behavioural model: [`variants/behavioral_sim/ring_osc.v`](variants/behavioral_sim/ring_osc.v)

A ring oscillator is an odd number of inverters in a loop. Its period is

$$T = 2\,N\,t_d$$

where *N* is the number of stages and *t<sub>d</sub>* the delay of one stage. Instead of tuning *t<sub>d</sub>* with a voltage, this DCO changes **N**. A 511-stage chain is built, and the 16-bit DWC selects which tap feeds back to the start:

```
index = 19 − 2·((DWC − 32768) >> 8)      clamped to [1, 509]
```

- Every 256 LSBs of DWC move the tap by 2 stages, keeping the inversion count odd.
- The centre code 32768 selects tap 19 → 20 stages × 2 × 125 ps = **5 ns (200 MHz)** in the behavioural model.
- **Glitch-safe tap switching:** the new index is latched only on the *falling* edge of the current feedback tap, so the loop length never changes in the middle of a high pulse.
- In the FPGA build, each inverter is a `LUT1` primitive kept with `dont_touch` and the combinational loop is explicitly allowed.

<p align="center">
  <img src="docs/images/ring_oscillator_concept.png" height="170" alt="Ring oscillator"/>
  <img src="docs/images/dco_dwc_vs_frequency.png" height="260" alt="DCO frequency vs DWC: linear"/>
</p>
<p align="center"><i>DCO frequency vs control word: linear across the tuning range.</i></p>

### 5. Programmable frequency divider

> [`rtl/divider/freqDivIntN.v`](rtl/divider/freqDivIntN.v) (fixed ÷20 original: [`freq_div.v`](rtl/divider/freq_div.v))

A mod-N counter built from a full adder and a register. Its output goes high when the count wraps and low at N/2. For **odd N**, a negative-edge flip-flop stretches the pulse by half a cycle, giving a near-50 % duty cycle for any N > 1. N is reloaded only at wrap-around, so the ΔΣ modulator can change it every cycle without glitches.

<p align="center">
  <img src="docs/images/int_n_divider_n5.png" width="49%" alt="Divide by 5"/>
  <img src="docs/images/int_n_divider_n8.png" width="49%" alt="Divide by 8"/>
</p>

### 6. Fractional-N: MASH 1-1-1 ΔΣ modulator

> [`rtl/sigma_delta/fracacc.v`](rtl/sigma_delta/fracacc.v)

To get a non-integer ratio such as 20.25, the divider must alternate between integers so that the **average** is 20.25. A single accumulator does this, but in a short repeating pattern that shows up as **fractional spurs** in the spectrum.

The **MASH 1-1-1** cascades three 11-bit accumulators. Each stage feeds its quantization error into the next, and the carry-outs combine as

$$\Delta N = c_1 + (1 - z^{-1})\,c_2 + (1 - z^{-1})^2\,c_3 \in [-3, +4]$$

This pushes quantization noise to high offset frequencies (**3rd-order shaping, 60 dB/decade**), where the loop filter rejects it.

<p align="center">
  <img src="docs/images/mash111_schematic.png" width="58%" alt="MASH 1-1-1 schematic"/>
  <img src="docs/images/mash111_noise_shaping_psd.png" width="38%" alt="60 dB/decade noise shaping"/>
</p>

| First-order accumulator: strong spurs | MASH 1-1-1: spurs suppressed |
|---|---|
| <img src="docs/images/spectrum_first_order_accumulator.png"/> | <img src="docs/images/spectrum_mash111.png"/> |

### 7. Clock-domain-crossing async FIFO

> [`rtl/cdc_fifo/`](rtl/cdc_fifo/): [`fifo1.v`](rtl/cdc_fifo/fifo1.v) (top) · [`fifo_mem.v`](rtl/cdc_fifo/fifo_mem.v) · [`wptr_full.v`](rtl/cdc_fifo/wptr_full.v) · [`rptr_empty.v`](rtl/cdc_fifo/rptr_empty.v) · [`sync_w2r.v`](rtl/cdc_fifo/sync_w2r.v) · [`sync_r2w.v`](rtl/cdc_fifo/sync_r2w.v)

The ADPLL creates a second, much faster clock domain. Data produced at the reference rate can't simply be sampled by `clk_adpll` (or the other way round) without risking metastability. The FIFO is the safe bridge between them.

| Design choice | Why |
|---|---|
| **Dual-port RAM, 256 × 8 bit** (`ASIZE = 8`, `DSIZE = 8`) | The write port is clocked only by `wclk` and the read address is used only in the `rclk` domain, so neither side touches the other's logic |
| **Gray-coded pointers** (n+1 bits, binary internally for addressing) | Only one bit changes per increment, so a pointer sampled mid-transition is off by at most one: never a wild value |
| **2-flop synchronizers** (`sync_w2r`, `sync_r2w`) | Each pointer crosses into the other domain through two flip-flops before it is compared, giving metastability time to resolve |
| **Full** = next write Gray pointer equals synced read pointer with its top 2 bits inverted · **Empty** = next read Gray pointer equals synced write pointer | Flags are computed in their own domain and registered. They are *pessimistic*: the FIFO may look full or empty for a couple of cycles longer than it is, but never overflows or underflows |
| **`lock` input gates `winc` and `rinc`** | Nothing is written or read until the ADPLL reports lock, so no data is clocked by an unsettled DCO |

**Verified in both directions** (testbenches in [`sim/fifo/`](sim/fifo/)):

| Testbench | Write clock | Read clock |
|---|---|---|
| [`tb_fifo_fast_write_slow_read.v`](sim/fifo/tb_fifo_fast_write_slow_read.v) | 2 GHz (DCO side) | 100 MHz |
| [`tb_fifo_slow_write_fast_read.v`](sim/fifo/tb_fifo_slow_write_fast_read.v) | 100 MHz | 2 GHz (DCO side); reads automatically whenever not empty |

**With the ADPLL:** below, writes on `clk_ref` and reads on `clk_adpll` stay idle until `locked_out` rises (about 610 ns). Then data streams through and `rempty` drops.

<p align="center"><img src="docs/images/async_fifo_waveform_write.png" width="70%" alt="FIFO enabled after ADPLL lock"/></p>

<details>
<summary><b>FIFO schematic and read-side waveform</b></summary>
<img src="docs/images/async_fifo_schematic.png" width="100%"/>
<img src="docs/images/async_fifo_waveform.png" width="70%"/>
</details>

---

## Results

### Lock performance (behavioural simulation, Vivado xsim)

| Configuration | Target | Average output period | Equivalent frequency | RMS jitter | Peak-to-peak jitter |
|---|---|---|---|---|---|
| 100 MHz ref, ÷20 (original 2 GHz DCO) | 2.000 GHz | **500.18 ps** | **2000.0 MHz** (measured after 10 µs) | ≈ 0 ps (after 3 µs) | 20 ps (incl. lock transient) |
| 10 MHz ref, N = 20 | 200.000 MHz | **5000.06 ps** | **199.998 MHz** | 285.9 ps | 1200 ps |
| 10 MHz ref, N = 20.25 (MASH) | 202.500 MHz | **4938.51 ps** | **202.49 MHz** | 281.4 ps | 1800 ps |

- **Lock time:** the DWC settles in about **2.2 µs** in the 2 GHz configuration.
- **Accuracy:** measured from the average period, the locked frequency is within **0.01 %** of target. The slides also report about 0.3 % "error". That figure is the mean of *instantaneous* frequency (1/period), which is biased upward when the DCO dithers between two taps. It reflects the dithering, not a frequency offset.
- **Why the jitter?** The DCO has a coarse step of 2 inverter stages, so the loop hits the target on average by alternating between neighbouring taps. The period histogram shows the two levels. A finer DCO step (for example, fractional delay cells) would cut this jitter.

**10 MHz → 200 MHz**

<p align="center"><img src="docs/images/result_10_to_200mhz.png" width="85%" alt="10 MHz to 200 MHz lock"/></p>
<p align="center"><img src="docs/images/result_10_to_200mhz_waveform.png" width="85%" alt="Locked waveform: error oscillating around 0, finalN = 20"/></p>

**10 MHz → 202.5 MHz (fractional-N)**

<p align="center"><img src="docs/images/result_10_to_202p5mhz.png" width="85%" alt="10 MHz to 202.5 MHz lock"/></p>
<p align="center"><img src="docs/images/result_10_to_202p5mhz_waveform.png" width="85%" alt="Fractional-N waveform: finalN toggling around 20"/></p>

<details>
<summary><b>📈 More: 2 GHz lock analysis and spectra</b></summary>

**100 MHz → 2 GHz:** reference, DCO and feedback frequency, DWC settling, period histogram

<img src="docs/images/lock_2ghz_analysis.png" width="100%"/>

**DCO spectrum and quantization phase noise**, 100 MHz reference and 10 MHz reference:

<img src="docs/images/mash_results_100mhz_ref.png" width="49%"/> <img src="docs/images/mash_results_10mhz_ref.png" width="49%"/>
</details>

### FPGA synthesis (Xilinx Kintex-7 `xc7k70tfbv676-1`)

| Metric | Value |
|---|---|
| Timing | **All constraints met**: WNS +5.924 ns · WHS +0.099 ns · WPWS +4.090 ns |
| Slice LUTs | 6.42 % (PFD + TDC 4.22 %, DCO 1.65 %, PI 0.31 %, MASH 0.18 %, divider 0.05 %) |
| Slice registers | 1.35 % |
| On-chip power (Vivado estimate) | **0.169 W → 0.099 W** after optimization |

<details>
<summary><b>🧾 Vivado reports</b></summary>

<img src="docs/images/timing_summary.png" width="80%"/>
<img src="docs/images/utilization_hierarchy.png" width="80%"/>
<img src="docs/images/power_before_optimization.png" width="80%"/>
</details>

---

## Optimizations

| # | Change | Why |
|---|---|---|
| 1 | **Vernier TDC**: the start pulse runs through 2 × 25 ps gates per cell while the sampling edge runs through 2 × 15 ps gates | Resolution is set by the *difference* in cell delays: **50 ps → 20 ps** |
| 2 | TDC length **2048 → 1024 cells** | Halves TDC area and power |
| 3 | Fewer gates in PI overflow/underflow detection | Smaller loop filter |
| 4 | Fewer ring-oscillator inverters | Less area, faster simulation |

<p align="center"><img src="docs/images/vernier_tdc_cell.png" width="55%" alt="Vernier TDC cell"/></p>

---

## Bonus features

| Bonus | Idea | Where |
|---|---|---|
| **1. Clock-domain crossing via async FIFO** | 256 × 8 dual-port FIFO, write on the reference clock and read on the DCO clock, Gray-coded pointers through 2-flop synchronizers, enabled only after lock | [`rtl/cdc_fifo/`](rtl/cdc_fifo/), see [section 7](#7-clock-domain-crossing-async-fifo) |
| **2. Lock detector + adaptive "gear-shifting" loop filter** | Declares lock after the TDC phase error stays below a threshold (500 LSB in this build; module default 4) for 64 consecutive comparisons. Before lock, the PI uses high gains (wide bandwidth, fast acquisition); after lock it switches to low gains (narrow bandwidth, low jitter) | [`variants/lock_detector_gear_shift/`](variants/lock_detector_gear_shift/), see [`lock.v`](variants/lock_detector_gear_shift/rtl/lock.v) and `gear_shifting` in [`PIC.v`](variants/lock_detector_gear_shift/rtl/PIC.v) |
| **3. Dynamic integer-N divider + MASH 1-1-1** | Divide by any N > 1 with balanced duty cycle; fractional-N via 3rd-order ΔΣ | Main design: [`freqDivIntN.v`](rtl/divider/freqDivIntN.v), [`fracacc.v`](rtl/sigma_delta/fracacc.v) |

<p align="center">
  <img src="docs/images/lock_detector_gear_shift.png" width="55%" alt="Gear shifting: phase error, DWC and frequency vs time"/>
</p>


---

## Repository layout

```
ADPLL/
├── rtl/                         Main design (FPGA-implementation build)
│   ├── top/                     top_module.v · Par_1_and_PIC.v (PFD+TDC+PI wrapper)
│   ├── pfd_tdc/                 PFD, TDC, TDC cell, thermometer-to-binary, gates
│   ├── loop_filter/             PIC.v: PI controller, shift-add multiplier, register
│   ├── dco/                     ring_osc.v (LUT1 inverter chain) · hard_inverter.v
│   ├── divider/                 freqDivIntN.v (programmable ÷N) · freq_div.v (fixed ÷20)
│   ├── sigma_delta/             fracacc.v: MASH 1-1-1 and 1st-order accumulators
│   ├── cdc_fifo/                Async FIFO: fifo1 (top), dual-port RAM, Gray pointers, 2-FF syncs
│   └── common/                  ripple-carry full adder, muxes, sign detectors
├── sim/                         Testbenches (top-level, PFD, PFD+TDC, PFD+TDC+PI, multiplier)
│   ├── fifo/                    FIFO testbenches: fast→slow and slow→fast clock domains
│   └── waveforms/               Vivado waveform configurations (.wcfg)
├── constraints/adpll.xdc        Clocks (10 MHz ref, 200 MHz DCO, ÷20 feedback), loop-breaking, CDC
├── variants/
│   ├── behavioral_sim/          ring_osc.v + top_module.v with gate delays: used for the lock results
│   └── lock_detector_gear_shift/  Complete design with Bonus 2 (lock detector, gear shifting, Vernier TDC)
├── analysis/                    Python post-processing of simulation dumps
│   ├── adpll_analysis.py        Frequency/lock/jitter report and plots from adpll_system_data.csv
│   ├── fft_spectrum.py          DCO spectrum and phase noise from dco_periods.txt
│   └── fft_welch.py             Welch-averaged version of the above
└── docs/
    ├── ADPLL_presentation.pdf   Full project presentation (49 slides)
    └── images/                  Figures used in this README
```

---

## How to run

### Behavioural simulation (Vivado xsim)

1. Create a Vivado project and add every file under `rtl/` **except** `rtl/dco/ring_osc.v`, `rtl/dco/hard_inverter.v` and `rtl/top/top_module.v`.
2. Add **`variants/behavioral_sim/ring_osc.v`** and **`variants/behavioral_sim/top_module.v`** instead. These use `#125` ps gate delays so the ring oscillates in simulation.
3. Add `sim/tb_adpll_top_module.v` as the simulation source, set top to `tb_top_module` and run.
4. The testbench writes **`adpll_system_data.csv`** (clocks and DWC over time) and **`dco_periods.txt`** (every DCO period) to the simulation directory.

> To change the output frequency, edit `N` (integer part) and `fracN` (fractional part, /2048) in `top_module.v`.

### Async FIFO simulation

Add `rtl/cdc_fifo/*.v` and **one** of the testbenches in `sim/fifo/` (both declare a module named `tb_fifo1`), set top to `tb_fifo1` and run. Both testbenches leave the FIFO's `lock` port unconnected. Connect it to `1'b1` (standalone test) or to the ADPLL's `LOCK_ACHIEVED`, otherwise the gated enables stay unknown and nothing is written.

### Analysis

```bash
pip install numpy pandas matplotlib scipy
python analysis/fft_spectrum.py dco_periods.txt       # spectrum + phase-noise plots
python analysis/fft_welch.py    dco_periods.txt       # Welch PSD
python analysis/adpll_analysis.py                     # set csv_filename at the top first
```

### FPGA build

Use the files in `rtl/` and `constraints/adpll.xdc`, with `top_module` as the top, on a 7-series part (results above are for `xc7k70tfbv676-1`).

---

## Notes on this snapshot

The code is kept exactly as submitted. A few things to know when reusing it:

- `rtl/top/top_module.v` does not connect the DCO's `enable` input, which starts the ring on hardware. Drive it high before running on a board.
- In the main build, `not_gate.v` uses 150 ps per inverter (300 ps per TDC cell). The 50 ps/LSB measurement in the slides comes from the earlier 25 ps-gate TDC, which is kept in `variants/lock_detector_gear_shift/`.
- Some code comments are from earlier iterations: the gain comments in `PIC.v` (actual values: Kp = 1.75, Ki = 0.75), "2 GHz" in `ring_osc.v` (200 MHz in the current configuration), and the "100 MHz" clock comment in the top testbench (it generates 10 MHz).
- `sim/tb_part_1.v` and `sim/tb_part_1_phase_sweep.v` were written for an earlier `Part_1` that exposed `up`/`down` ports and a 12-bit TDC output; update the port list to reuse them. Both declare a module named `Part_1_tb`, so add only one at a time. `sim/tb_pic.v` is kept for reference with its tests commented out.
- `rtl/cdc_fifo/fifo1.v` has a `lock` input that both FIFO testbenches predate; to run them, add `.lock(1'b1)` to the `fifo1` instance. The top module that instantiates the ADPLL and FIFO together (shown in the waveform above) is not part of this snapshot.
- The ring-oscillator DCO depends on gate delays. Its frequency on a real FPGA depends on placement, voltage and temperature, so the absolute frequencies above are simulation results.

---

## Credits

Designed by **Team ELEC_006**. The asynchronous FIFO bonus follows C. E. Cummings, *"Simulation and Synthesis Techniques for Asynchronous FIFO Design"*, SNUG 2002.
