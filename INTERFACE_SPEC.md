# FILTER DAQ - INTERFACE SPECIFICATION

**Document Version:** 1.0  
**Date:** November 10, 2025  
**Author:** Design Team  
**Status:** FINAL - CONTRACTUAL DOCUMENT

---

## 1. Purpose

This document defines the **CONTRACTUAL INTERFACE REQUIREMENTS** between:
- **Producer:** External system that provides data (sensor, ADC, external FPGA, etc.)
- **Consumer:** This Filter DAQ module (filter_daq.sv)

**This is a BINDING CONTRACT.** Violations will result in undefined behavior.

---

## 2. Signal Definitions

### 2.1 Inputs (From Producer to Consumer)

| Signal | Type | Width | Clock Domain | Description |
|--------|------|-------|--------------|-------------|
| `clk_i` | Clock | 1 bit | Local (100MHz) | Consumer's system clock |
| `rstn_i` | Reset | 1 bit | Async | Active-low reset (async) |
| `data_av_ai` | Control | 1 bit | **ASYNC** | Data available trigger |
| `data_i` | Data | 16 bits | **ASYNC** | Data input |

### 2.2 Outputs (From Consumer to Other Modules)

| Signal | Type | Width | Clock Domain | Description |
|--------|------|-------|--------------|-------------|
| `avg_o` | Data | 16 bits | clk_i | Average of 8 samples |
| `avg_valid` | Status | 1 bit | clk_i | Average is valid |

---

## 3. TIMING CONTRACT (MANDATORY REQUIREMENTS)

### 3.1 Clock Specification

- **Nominal Frequency:** 100 MHz
- **Period (T_CLK):** 10 ns
- **Duty Cycle:** 50% ± 5%
- **Jitter:** < 100 ps RMS

### 3.2 Asynchronous Input Timing

The Producer **MUST GUARANTEE** the following timing relationship:

```
╔════════════════════════════════════════════════════════════════╗
║                   TIMING PARAMETERS                            ║
╠════════════════════════════════════════════════════════════════╣
║                                                                ║
║  T_SETUP  (Setup Time):                                       ║
║    → MINIMUM: 1 clock cycle (10 ns @ 100MHz)                 ║
║    → RECOMMENDED: 2 clock cycles (20 ns) for margin          ║
║                                                                ║
║  T_HOLD (Hold Time):                                          ║
║    → MINIMUM: 3 clock cycles (30 ns @ 100MHz)                ║
║    → RECOMMENDED: 4 clock cycles (40 ns) for margin          ║
║                                                                ║
║  T_VALID (Total Valid Window):                                ║
║    → MINIMUM: T_SETUP + T_HOLD = 4 cycles (40 ns)            ║
║    → RECOMMENDED: 6 cycles (60 ns)                            ║
║                                                                ║
║  T_PULSE (data_av_ai pulse width):                            ║
║    → MINIMUM: 1 clock cycle (10 ns)                          ║
║    → MAXIMUM: No limit (will be de-asserted by Producer)     ║
║                                                                ║
║  T_SPACING (time between consecutive triggers):               ║
║    → MINIMUM: 10 clock cycles (100 ns)                       ║
║    → RECOMMENDED: 20 clock cycles (200 ns)                   ║
║                                                                ║
╚════════════════════════════════════════════════════════════════╝
```

### 3.3 Timing Diagram (CONTRACTUAL)

```
Time (ns):  0    10   20   30   40   50   60   70   80
            ↓    ↓    ↓    ↓    ↓    ↓    ↓    ↓    ↓
clk_i:      ┐  ┌─┐  ┌─┐  ┌─┐  ┌─┐  ┌─┐  ┌─┐  ┌─┐  ┌─
            └──┘ └──┘ └──┘ └──┘ └──┘ └──┘ └──┘ └──┘ └──
Cycle:      0    1    2    3    4    5    6    7    8

══════════════════════════════════════════════════════════════════
PRODUCER REQUIREMENTS (CONTRACTUAL):
══════════════════════════════════════════════════════════════════

data_i:     OLD ═══ 1500 ═══════════════════════════ 2000 ═══════
            ↑       └───────────────────────────────┘       ↑
            │       T_VALID ≥ 40ns (4 cycles)                │
            │       MANDATORY STABLE WINDOW                  │
         Can be    ↑                               ↑      Can be
         anything  T_SETUP                    T_HOLD       anything

data_av_ai: ───────┐                           ┌─────────────────
                   └───────────────────────────┘
                   ↑                           ↑
              Assert @ 10ns                De-assert
              (after T_SETUP)              (producer's choice)

══════════════════════════════════════════════════════════════════
CONSUMER BEHAVIOR (INFORMATIONAL):
══════════════════════════════════════════════════════════════════

Internal:   ───────────┐sync1┌────────────────────────────────
Sync Stage 1           └─────┘
                       @ 10ns

Internal:   ───────────────────┐sync2┌────────────────────────
Sync Stage 2                   └─────┘
(data_av_sync)                 @ 20ns

Internal:   ───────────────────────┐sample┌────────────────────
Shift Reg                          └──────┘
Samples data_i                     @ 20ns
                                   
                                   ↑
                    Consumer reads data_i HERE!
                    (20ns after trigger assertion)
                    
                    Safety Margin = 40ns - 20ns = 20ns ✅
```

### 3.4 Setup Time (T_SETUP) Definition

**Definition:** The minimum time that `data_i` must be stable **BEFORE** `data_av_ai` rises.

**Requirement:**
```systemverilog
// Producer pseudocode:
data_i = new_value;           // Step 1: Set data
#(T_SETUP);                   // Step 2: Wait T_SETUP ≥ 10ns
data_av_ai = 1'b1;           // Step 3: Assert trigger
```

**Rationale:** Ensures data has settled before the trigger arrives.

### 3.5 Hold Time (T_HOLD) Definition

**Definition:** The minimum time that `data_i` must remain stable **AFTER** `data_av_ai` rises.

**Requirement:**
```systemverilog
// Producer pseudocode:
data_av_ai = 1'b1;           // Step 1: Assert trigger
#(T_HOLD);                   // Step 2: Wait T_HOLD ≥ 30ns
data_i = next_value;         // Step 3: NOW safe to change
```

**Rationale:** 
- Consumer has 2-cycle synchronizer latency
- Samples data_i at cycle 2 (20ns)
- T_HOLD = 30ns gives 10ns margin (30-20=10)

---

## 4. VIOLATION CONSEQUENCES

### 4.1 Setup Time Violation (T_SETUP < 10ns)

**Scenario:** data_i changes less than 10ns before data_av_ai rises

**Consequences:**
- data_i may not have settled to final value
- Consumer may sample transitioning data
- Metastability possible
- **Result:** Corrupted sample

**Example:**
```
Time:     0    5    10   15
          ↓    ↓    ↓    ↓
data_i:   OLD ───┐ NEW ════
                 └─── (glitch!)
                 
data_av_ai: ────────┐
                    └───
                    ↑
            TOO CLOSE! ❌
            Only 5ns setup (need 10ns)
```

### 4.2 Hold Time Violation (T_HOLD < 30ns)

**Scenario:** data_i changes less than 30ns after data_av_ai rises

**Consequences:**
- Consumer synchronizer has 2-cycle latency
- Consumer samples at 20ns
- If data_i changes at 15ns → RACE CONDITION!
- **Result:** Undefined sample value

**Example:**
```
Time:     0    10   15   20
          ↓    ↓    ↓    ↓
data_av_ai: ───┐    ┌────
               └────┘
               
data_i:   1500 ════┤ 2000
                   ↑    ↑
              Change  Sample
              @ 15ns  @ 20ns
              
              RACE! ❌
              Consumer might see:
              - 1500 (if timing lucky)
              - 2000 (if timing unlucky)
              - 17xx (partial bits changed!)
```

### 4.3 Spacing Violation (T_SPACING < 100ns)

**Scenario:** Back-to-back data_av_ai assertions

**Consequences:**
- Previous sample still being processed
- Shift register, median filter, FSM busy
- New trigger ignored or causes corruption
- **Result:** Lost sample or system hang

---

## 5. COMPLIANCE VERIFICATION

### 5.1 Producer's Responsibility

The Producer **MUST** implement the following:

1. **Timing Generation:**
   ```systemverilog
   // Example compliant Producer code:
   
   task send_sample(input [15:0] data);
       data_i = data;                    // Set data
       #20ns;                            // Wait T_SETUP (2x margin)
       data_av_ai = 1'b1;               // Trigger
       #10ns;                            // Pulse width
       data_av_ai = 1'b0;               // De-assert
       #40ns;                            // Wait T_HOLD + margin
       // NOW safe to change data_i
   endtask
   ```

2. **Timing Checklist:**
   - [ ] data_i stable ≥10ns before data_av_ai ↑
   - [ ] data_i stable ≥30ns after data_av_ai ↑
   - [ ] data_av_ai pulse ≥10ns wide
   - [ ] ≥100ns gap between consecutive triggers

### 5.2 Consumer's Assumptions

The Consumer (filter_daq.sv) **ASSUMES:**

- All timing requirements are met
- No protection against violations
- Violations → undefined behavior
- **Trust-based contract**

### 5.3 Testbench Verification

**Provided testbenches:**

1. **filter_daq_tb.sv:**
   - Compliant stimulus
   - SVA assertions to CHECK Producer compliance
   - Will report violations with `$error`

2. **filter_daq_tb_protocol_violation.sv:**
   - Intentionally violates protocol
   - Educational: shows what happens with violations
   - DO NOT use as reference for Producer design!

**SVA Assertion Example:**
```systemverilog
// In testbench:
property data_stability;
    @(posedge clk) disable iff (!rstn)
    $rose(data_av_ai) |-> ##[0:3] $stable(data_i);
endproperty

assert property (data_stability)
    else $error("VIOLATION: data_i not stable for T_HOLD!");
```

---

## 6. DESIGN RATIONALE

### 6.1 Why NOT Synchronize data_i?

**Question:** Since data_i is asynchronous, why not use a synchronizer?

**Answer:**

1. **Resource Cost:**
   - Synchronizing 16-bit data = 32 flip-flops
   - Synchronizing only control = 2 flip-flops
   - **Savings: 94%**

2. **Latency:**
   - data_i path: 0 cycles (direct)
   - data_av_ai path: 2 cycles (synchronizer)
   - No additional delay

3. **Valid-Data Window:**
   - Protocol guarantees data_i stable when sampled
   - Consumer samples 2 cycles after trigger
   - T_HOLD ensures data still stable

4. **Industry Standard:**
   - Common practice: synchronize control, trust data
   - Used in: I2C, SPI, async FIFOs, etc.

### 6.2 Why 3 Cycles Hold Time?

**Calculation:**

```
Consumer synchronizer latency: 2 cycles (20ns)
Minimum margin for safety:    1 cycle (10ns)
                              ────────────────
T_HOLD requirement:            3 cycles (30ns)
```

**Why not less?**
- Clock domain crossing uncertainty
- Clock jitter tolerance
- Temperature/voltage variations
- Industry best practice: ≥1 cycle margin

**Why not more?**
- Flexibility for Producer
- Still safe with minimum
- Can increase if needed

---

## 7. MODIFICATION HISTORY

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | 2025-11-10 | Design Team | Initial release |

---

## 8. APPROVAL

This interface specification is **CONTRACTUAL** and **BINDING**.

**Producer Team:** Must implement compliant timing  
**Consumer Team:** Assumes compliant Producer  
**Verification Team:** Must verify compliance

**Approved by:**
- [ ] Producer Lead: _________________ Date: _______
- [ ] Consumer Lead: _________________ Date: _______
- [ ] Verification Lead: _____________ Date: _______

---

## 9. REFERENCES

1. IEEE Std 1800-2017 (SystemVerilog)
2. "Clock Domain Crossing (CDC) Design & Verification Techniques"
3. Xilinx UG949 - "UltraScale Architecture Design Methodology"
4. Project Design Specification Document
5. filter_daq.sv (Consumer implementation)
6. filter_daq_tb.sv (Verification testbench)

---

## 10. CONTACT

For questions regarding this interface specification:

**Technical Lead:** [Your Name]  
**Email:** [your.email@project.com]  
**Last Updated:** November 10, 2025

---

**END OF SPECIFICATION**

