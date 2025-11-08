# Εξήγηση 1ης Εργαστηριακής Άσκησης - System Verilog Counter

## Περιγραφή της Άσκησης

Η άσκηση ζητάει να φτιάξουμε έναν **5-bit απαριθμητή (counter)** με τα εξής χαρακτηριστικά:
- **Παράλληλη φόρτωση δεδομένων** (load)
- **Σήμα enable** για την απαρίθμηση
- **Ασύγχρονο reset** (αρνητικής λογικής)
- **Έλεγχος τιμών** (match_o όταν count = 3 ή 10)

---

## Ανάλυση του counter.sv

### Τι είναι το Module; (Class ή Function;)

**ΑΠΑΝΤΗΣΗ: Το module είναι πιο κοντά σε CLASS παρά σε function!**

#### Module vs Java Class vs Function

| Χαρακτηριστικό | Module (SystemVerilog) | Java Class | Java Function/Method |
|---------------|------------------------|------------|---------------------|
| **Έχει state (μνήμη)** | ✅ Ναι (registers) | ✅ Ναι (instance variables) | ❌ Όχι (local vars μόνο) |
| **Μπορείς να δημιουργήσεις instances** | ✅ Ναι (πολλά counters) | ✅ Ναι (`new Counter()`) | ❌ Όχι (απλά καλείς) |
| **Έχει inputs/outputs** | ✅ Ναι (ports) | ✅ Ναι (parameters/return) | ✅ Ναι (params/return) |
| **Τρέχει συνέχεια** | ✅ Ναι (hardware πάντα "on") | ❌ Όχι | ❌ Όχι |
| **Παράλληλη εκτέλεση** | ✅ Ναι (όλα τρέχουν μαζί) | ❌ Όχι (σειριακά) | ❌ Όχι (σειριακά) |

**Αναλογία:**
```java
// Java Class (πιο κοντά στο module!)
public class Counter {
    // State (σαν registers)
    private int count = 0;
    
    // Constructor
    public Counter() { }
    
    // Methods που αλλάζουν state
    public void clockTick(boolean load, boolean enable, int data) {
        if (load) count = data;
        else if (enable) count++;
    }
    
    // Methods που διαβάζουν state
    public int getCount() { return count; }
    public boolean isMatch() { return (count == 3 || count == 10); }
}

// Μπορείς να δημιουργήσεις πολλά instances:
Counter counter1 = new Counter();
Counter counter2 = new Counter();
```

**SystemVerilog Module:**
```systemverilog
module counter(...);
    // State (registers)
    logic [4:0] count_o;
    
    // "Methods" (always blocks)
    always_ff @(posedge clk_i) begin
        if (load_i) count_o <= data_i;
        else if (en_i) count_o <= count_o + 1;
    end
endmodule

// Μπορείς να δημιουργήσεις πολλά instances:
counter counter1 (.clk_i(clk), ...);
counter counter2 (.clk_i(clk), ...);
```

**Γιατί ΔΕΝ είναι function;**
- ❌ Η function **δεν έχει state** - ξεχνάει τα πάντα μετά το return
- ❌ Η function **καλείται και τελειώνει** - το module τρέχει συνέχεια
- ❌ Η function **επιστρέφει ένα value** - το module έχει πολλά outputs

#### Γιατί στις σημειώσεις είπαμε "σαν συνάρτηση";

Στις αρχικές σημειώσεις είχαμε πει:
> "Το module είναι σαν συνάρτηση αλλά στο hardware"

**Αυτό ήταν για να καταλάβεις:**
- ✅ Ότι το module **παίρνει inputs και δίνει outputs** (σαν function)
- ✅ Ότι το module είναι **reusable** (σαν function)
- ✅ Ότι το module **ενθυλακώνει λογική** (encapsulation)

**Αλλά στην πραγματικότητα:**
- **Module = Hardware Component = Class**
- Μπορεί να έχει **state** (registers που κρατούν τιμές)
- Μπορεί να έχει **πολλά outputs** ταυτόχρονα
- **Τρέχει παράλληλα** με άλλα modules

**Ακριβέστερη αναλογία:**
```
Module ≈ Java Class με:
  - Instance variables (registers/wires)
  - Constructor (initial/reset)
  - Multiple methods που τρέχουν ΠΑΡΑΛΛΗΛΑ (always blocks)
  - Getters/Setters (inputs/outputs)
```

#### Παράδειγμα: Πολλαπλά Instances

**Java:**
```java
Counter counter1 = new Counter();  // Instance 1
Counter counter2 = new Counter();  // Instance 2

counter1.increment();  // Αλλάζει μόνο το counter1
counter2.increment();  // Αλλάζει μόνο το counter2
```

**SystemVerilog:**
```systemverilog
// Στο testbench ή σε άλλο module:
counter counter1 (
    .clk_i(clk),
    .rstn_i(rst),
    .en_i(enable1),
    .count_o(count_out1),  // Ξεχωριστό output
    ...
);

counter counter2 (
    .clk_i(clk),
    .rstn_i(rst),
    .en_i(enable2),
    .count_o(count_out2),  // Ξεχωριστό output
    ...
);

// Και τα δύο counters τρέχουν ΤΑΥΤΟΧΡΟΝΑ (παράλληλα)!
```

**Το κλειδί:** Το module είναι **physical hardware** - κάθε instance είναι ένα **ξεχωριστό κύκλωμα** στο chip!

---

### 1. Δήλωση Module και Ports

```systemverilog
module counter (
    // Inputs
    input  logic       clk_i,      // Clock (active on rising edge)
    input  logic       rstn_i,     // Asynchronous reset (active low)
    input  logic       load_i,     // Synchronous load request
    input  logic       en_i,       // Synchronous count enable
    input  logic [4:0] data_i,     // Data to load (5-bit)

    // Outputs
    output logic [4:0] count_o,    // Counter value (5-bit)
    output logic       match_o     // 1 when count_o is 3 or 10
);
```

**Γιατί αυτές οι επιλογές;**

| Σήμα | Τύπος | Εξήγηση |
|------|-------|---------|
| `clk_i` | input | Το ρολόι είναι το "καρδιακός παλμός" του hardware - καθορίζει πότε αλλάζουν οι τιμές |
| `rstn_i` | input | **Αρνητικής λογικής** (`n` = negative) → ενεργό όταν = 0 |
| `load_i` | input | Σύγχρονο σήμα για να φορτώσεις τιμή από το `data_i` |
| `en_i` | input | Σύγχρονο σήμα για να ενεργοποιήσεις την απαρίθμηση |
| `data_i` | input [4:0] | **5 bits** = τιμές από 0 έως 31 (2^5 - 1) |
| `count_o` | output [4:0] | Η τρέχουσα τιμή του απαριθμητή (register) |
| `match_o` | output | Συνδυαστική έξοδος - ελέγχει αν count = 3 ή 10 |

**Naming Convention:**
- `_i` = input
- `_o` = output
- `rstn_i` = reset negative (αρνητικής λογικής)

---

### 2. Ακολουθιακή Λογική (Sequential Logic) - always_ff

```systemverilog
always_ff @(posedge clk_i or negedge rstn_i) begin
    if (!rstn_i) begin
        count_o <= 5'b00000;
    end else begin
        assert (!(load_i && en_i))
            else $error("counter: load_i and en_i must not be 1 at the same time");

        if (load_i) begin
            count_o <= data_i;
        end else if (en_i) begin
            count_o <= count_o + 1'b1;
        end
    end
end
```

#### Γιατί `always_ff`?
- Δημιουργεί **flip-flops** (registers με μνήμη)
- Εκτελείται **μόνο σε clock edges** (posedge clk_i)
- **Κρατάει την τιμή** μεταξύ των clock cycles

#### Sensitivity List: `@(posedge clk_i or negedge rstn_i)`

**Τι σημαίνει αυτό;**
- `posedge clk_i` → Εκτελείται στην **ανερχόμενη ακμή** του ρολογιού (0→1)
- `negedge rstn_i` → Εκτελείται όταν το reset πάει από 1→0 (**ασύγχρονο reset**)

**Γιατί OR και όχι μόνο το clk_i?**
Γιατί θέλουμε το reset να λειτουργεί **ασύγχρονα** (ανεξάρτητα από το ρολόι).

```
Clock:     ___     ___     ___
          |   |   |   |   |   |
       ___|   |___|   |___|   |___
             ↑       ↑       ↑
           posedge posedge posedge

Reset:   _____________
                       \_________
                        ↓
                     negedge (ασύγχρονο!)
```

#### Priority (Προτεραιότητα)

```systemverilog
if (!rstn_i)         → 1η προτεραιότητα (ασύγχρονο reset)
else if (load_i)     → 2η προτεραιότητα (φόρτωση)
else if (en_i)       → 3η προτεραιότητα (απαρίθμηση)
else                 → Hold (κράτα την τιμή)
```

**Γιατί αυτή η σειρά?**
1. **Reset πρώτος** → Πρέπει να μπορείς να "σβήσεις" τον counter οποιαδήποτε στιγμή
2. **Load δεύτερο** → Αν θέλεις να φορτώσεις τιμή, δεν ενδιαφέρει το enable
3. **Enable τρίτο** → Μόνο αν δεν έχεις reset ή load, τότε μετράς

#### Non-Blocking Assignment: `<=`

```systemverilog
count_o <= count_o + 1'b1;  // ✅ Σωστό για always_ff
count_o = count_o + 1;      // ❌ Λάθος - blocking assignment
```

**Τι σημαίνει `<=` (non-blocking)?**
- Όλες οι αναθέσεις γίνονται **παράλληλα** στο τέλος του clock cycle
- Προσομοιάζει το πραγματικό hardware (όλα τα flip-flops update ταυτόχρονα)

**Java Analogy:**
```java
// Blocking (=) - σειριακά
temp = a;
a = b;
b = temp;  // Swap

// Non-blocking (<=) - παράλληλα
a_next = b;
b_next = a;
// Στο τέλος:
a = a_next;
b = b_next;  // Swap χωρίς temp!
```

#### Assert Statement

```systemverilog
assert (!(load_i && en_i))
    else $error("counter: load_i and en_i must not be 1 at the same time");
```

**Γιατί το βάλαμε;**
- Η άσκηση λέει: *"Τα σήματα load_i και en_i δεν μπορούν να είναι ενεργά ταυτόχρονα"*
- Το `assert` ελέγχει **κατά την προσομοίωση** αν παραβιάζεται αυτός ο κανόνας
- **Δεν συντίθεται σε hardware** (μόνο για testing)

#### Wrap-around στο 31→0

```systemverilog
count_o <= count_o + 1'b1;
```

**Γιατί δεν χρειάζεται if για wrap-around?**
- Το `count_o` είναι 5-bit
- Αν είναι 31 (5'b11111) και προσθέσεις 1 → γίνεται 32 (6'b100000)
- Αλλά αποθηκεύεται μόνο τα 5 LSBs → 5'b00000 (0)
- **Φυσικό wrap-around!**

---

### 3. Συνδυαστική Λογική (Combinational Logic) - always_comb

```systemverilog
always_comb begin
    match_o = (count_o == 5'd3) || (count_o == 5'd10);
end
```

#### Γιατί `always_comb`?
- **Χωρίς μνήμη** - pure function
- Εκτελείται **αμέσως** όταν αλλάζει το `count_o`
- Δημιουργεί **συνδυαστική λογική** (gates, όχι flip-flops)

#### Γιατί `=` και όχι `<=`?
- Στο `always_comb` χρησιμοποιούμε **blocking assignment** (`=`)
- Θέλουμε η αλλαγή να γίνει **αμέσως**, όχι στο τέλος του clock cycle

#### Alternative: Assign Statement

Θα μπορούσαμε να γράψουμε και:
```systemverilog
assign match_o = (count_o == 5'd3) || (count_o == 5'd10);
```

**Πότε always_comb vs assign?**
- **assign** → Για απλές εκφράσεις (μία γραμμή)
- **always_comb** → Για πιο πολύπλοκη λογική (if/else, case)

---

### 4. Number Formats στο SystemVerilog

```systemverilog
5'b00000   // 5 bits, binary, value = 0
5'd3       // 5 bits, decimal, value = 3
5'd10      // 5 bits, decimal, value = 10
1'b1       // 1 bit, binary, value = 1
```

**Format:** `<width>'<base><value>`
- `<width>` → Πόσα bits
- `<base>` → `b` (binary), `d` (decimal), `h` (hex)
- `<value>` → Η τιμή

---

## Ανάλυση του counter_tb.sv (Testbench)

### Τι είναι Testbench?

**Testbench = "Εργαστήριο για testing"**
- **Δεν συντίθεται σε hardware** (είναι μόνο για simulation)
- Δημιουργεί **test scenarios** για να ελέγξει το design
- Σαν unit tests σε Java/Python

---

### 1. Timescale

```systemverilog
`timescale 1ns/1ps
```

**Τι σημαίνει;**
- **1ns** = Η μονάδα χρόνου για delays (π.χ. `#10` = 10 ns)
- **1ps** = Η ακρίβεια προσομοίωσης (precision)

---

### 2. Signal Declarations

```systemverilog
logic       clk_i;
logic       rstn_i;
logic       load_i;
logic       en_i;
logic [4:0] data_i;
logic [4:0] count_o;
logic       match_o;

int error_count = 0;
int test_count = 0;
```

**Διαφορά από το counter.sv:**
- **Χωρίς `input`/`output`** - το testbench είναι top-level module
- Χρησιμοποιούμε `int` για μετρητές (δεν είναι synthesizable, αλλά OK για testbench)

---

### 3. Module Instantiation (DUT)

```systemverilog
counter dut (
    .clk_i   (clk_i),
    .rstn_i  (rstn_i),
    .load_i  (load_i),
    .en_i    (en_i),
    .data_i  (data_i),
    .count_o (count_o),
    .match_o (match_o)
);
```

**DUT = Device Under Test**

**Τι κάνει αυτό?**
- Δημιουργεί **instance** του counter module
- Συνδέει τα ports με τα testbench signals
- Σαν να κάνεις `new Counter()` σε Java

**Σύνταξη:**
```systemverilog
.port_name (signal_name)
```
- Αριστερά → Το port του module
- Δεξιά → Το signal του testbench

---

### 4. Clock Generation

```systemverilog
parameter CLK_PERIOD = 10; // 10ns → 100MHz

initial begin
    clk_i = 0;
    forever #(CLK_PERIOD/2) clk_i = ~clk_i;
end
```

**Τι κάνει αυτό?**
1. Ξεκινάει με `clk_i = 0`
2. Κάθε 5ns (CLK_PERIOD/2) αλλάζει την τιμή: `clk_i = ~clk_i`
3. **Forever loop** → Το ρολόι δεν σταματάει ποτέ

```
clk_i:  _____     _____     _____
             |_____|     |_____|
        <-5ns-><-5ns->
        <---10ns--->
```

**Γιατί 100MHz?**
- 10ns period → f = 1/T = 1/(10×10⁻⁹) = 100 MHz
- Τυπική ταχύτητα για FPGA designs

---

### 5. Task για Checking

```systemverilog
task check_value(
    input logic [4:0] expected_count,
    input logic       expected_match,
    input string      test_name
);
    test_count++;
    #1; // Μικρή καθυστέρηση για settling
    if (count_o !== expected_count || match_o !== expected_match) begin
        $display("[%0t ns] TEST FAILED: %s", $time, test_name);
        $display("          Expected: count_o=%0d, match_o=%0b", expected_count, expected_match);
        $display("          Got:      count_o=%0d, match_o=%0b", count_o, match_o);
        error_count++;
    end else begin
        $display("[%0t ns] PASS: %s (count_o=%0d, match_o=%0b)", $time, test_name, count_o, match_o);
    end
endtask
```

**Τι είναι Task?**
- Σαν **function** αλλά για testbenches
- Μπορεί να έχει delays (`#1`)
- Μπορεί να κάνει display/error handling

**Γιατί `#1`?**
- Μετά από posedge clk, χρειάζεται λίγος χρόνος να "settle" τα signals
- 1ns delay είναι αρκετός για το simulation

**Γιατί `!==` αντί για `!=`?**
- `!==` → Case equality (ελέγχει και για x/z states)
- `!=` → Logical inequality (x/z γίνονται 0)

---

### 6. Task για Wait Clock

```systemverilog
task wait_clk(input int cycles = 1);
    repeat(cycles) @(posedge clk_i);
endtask
```

**Τι κάνει;**
- Περιμένει `cycles` posedge του clk_i
- **Default value = 1** → `wait_clk()` περιμένει 1 clock

**Syntax:**
- `@(posedge clk_i)` → Περίμενε μέχρι την επόμενη posedge
- `repeat(n)` → Κάνε κάτι n φορές

---

### 7. Test Cases (8 Tests)

#### TEST 1: Asynchronous Reset
```systemverilog
rstn_i = 0;  // Activate reset
#(CLK_PERIOD * 2);
check_value(5'd0, 1'b0, "Reset - Counter should be 0");
```

**Τι ελέγχει;**
- Όταν `rstn_i = 0` (reset active), το `count_o` πρέπει να γίνει 0 **αμέσως**
- Δεν περιμένει clock edge (ασύγχρονο)

---

#### TEST 2: Synchronous Load
```systemverilog
data_i = 5'd5;
load_i = 1;
wait_clk(1);
check_value(5'd5, 1'b0, "Load value 5");
```

**Τι ελέγχει;**
- Φορτώνει τιμή 5, 10, 3
- Ελέγχει αν το `match_o` ενεργοποιείται για 3 και 10

**Γιατί περιμένει clock?**
- Το load είναι **σύγχρονο** (χρειάζεται posedge clk)

---

#### TEST 3: Counting with Enable
```systemverilog
for (int i = 0; i <= 15; i++) begin
    if (i == 3 || i == 10) begin
        check_value(i[4:0], 1'b1, $sformatf("Count = %0d (match expected)", i));
    end else begin
        check_value(i[4:0], 1'b0, $sformatf("Count = %0d", i));
    end
    if (i < 15) wait_clk(1);
end
```

**Τι ελέγχει;**
- Μετράει από 0 έως 15
- Ελέγχει αν το `match_o = 1` όταν count = 3 ή 10

**`$sformatf`?**
- Formatted string (σαν `sprintf` σε C)
- Δημιουργεί dynamic test names

---

#### TEST 4: Hold Value
```systemverilog
wait_clk(3);
check_value(5'd15, 1'b0, "Hold value at 15 (en_i=0)");
```

**Τι ελέγχει;**
- Όταν `en_i = 0`, η τιμή πρέπει να παραμένει σταθερή

---

#### TEST 5: Wrap-around
```systemverilog
data_i = 5'd31;
load_i = 1;
wait_clk(1);
check_value(5'd31, 1'b0, "Load maximum value (31)");

en_i = 1;
wait_clk(1);
check_value(5'd0, 1'b0, "Wrap-around from 31 to 0");
```

**Τι ελέγχει;**
- Όταν count = 31 και μετράει +1 → πρέπει να γίνει 0 (wrap-around)

---

#### TEST 6: Load Priority
**Τι ελέγχει;**
- Το load έχει μεγαλύτερη προτεραιότητα από το enable

---

#### TEST 7: Detailed Match Signal Test
```systemverilog
match_val = 3;
data_i = match_val[4:0];
load_i = 1;
wait_clk(1);
check_value(match_val[4:0], 1'b1, "Match test - value 3 should match");
```

**Τι ελέγχει;**
- Ελέγχει **συγκεκριμένα** τις τιμές που πρέπει να κάνουν match (3, 10)
- Ελέγχει και τιμές που **ΔΕΝ** πρέπει να κάνουν match (0, 1, 7, 15, 25)

---

#### TEST 8: Full Count Cycle 0-31
```systemverilog
for (int i = 0; i <= 32; i++) begin
    automatic int expected_val = i % 32;
    automatic logic expected_match = (expected_val == 3 || expected_val == 10) ? 1'b1 : 1'b0;
    check_value(expected_val[4:0], expected_match, $sformatf("Full cycle count = %0d", expected_val));
    wait_clk(1);
end
```

**Τι ελέγχει;**
- Πλήρης κύκλος 0→31→0 (με wrap-around)
- Ελέγχει όλες τις τιμές

**`automatic`?**
- Δημιουργεί **local copy** της μεταβλητής σε κάθε iteration
- Αποφεύγει race conditions στο simulation

---

### 8. Final Report

```systemverilog
if (error_count == 0) begin
    $display("\n*** ALL TESTS PASSED ***\n");
end else begin
    $display("\n*** TEST FAILED - %0d errors detected ***\n", error_count);
end
```

**Τι κάνει;**
- Εμφανίζει "ALL TESTS PASSED" ή "TEST FAILED"
- Όπως ζητάει η άσκηση

---

### 9. Timeout Protection

```systemverilog
initial begin
    #100000; // 100 us timeout
    $display("\n[TIMEOUT] Simulation exceeded 100 us; terminating.");
    $finish;
end
```

**Γιατί χρειάζεται;**
- Αν κάτι πάει λάθος (π.χ. infinite loop), το simulation να σταματήσει
- **Safety mechanism**

---

## Συγκριτικός Πίνακας: always_ff vs always_comb

| Χαρακτηριστικό | always_ff | always_comb |
|---------------|-----------|-------------|
| **Τύπος λογικής** | Sequential (με μνήμη) | Combinational (χωρίς μνήμη) |
| **Sensitivity list** | `@(posedge clk)` | Αυτόματη - όλα τα inputs |
| **Assignment** | Non-blocking `<=` | Blocking `=` |
| **Δημιουργεί** | Flip-flops (registers) | Gates (AND, OR, etc.) |
| **Εκτέλεση** | Σε clock edges | Αμέσως όταν αλλάζουν inputs |
| **Java analogy** | Instance variable που αλλάζει με event | Static pure function |

---

## Πιθανές Ερωτήσεις του Καθηγητή

### 1. **Γιατί χρησιμοποιήσατε ασύγχρονο reset αντί για σύγχρονο;**

**Απάντηση:**
Η άσκηση ζητούσε **ασύγχρονο reset** (asynchronous reset).

**Πλεονεκτήματα ασύγχρονου:**
- ✅ Το reset λειτουργεί **αμέσως**, δεν περιμένει clock edge
- ✅ Χρήσιμο όταν το clock δεν λειτουργεί ακόμα (power-up)

**Μειονεκτήματα:**
- ❌ Μπορεί να δημιουργήσει **metastability** αν το reset απενεργοποιηθεί κοντά σε clock edge
- ❌ Πιο δύσκολο για timing analysis

**Σύγχρονο reset θα ήταν:**
```systemverilog
always_ff @(posedge clk_i) begin  // Μόνο posedge clk
    if (!rstn_i)
        count_o <= 0;
    // ...
end
```

---

### 2. **Γιατί χρησιμοποιήσατε `always_comb` για το match_o και όχι `assign`;**

**Απάντηση:**
Και οι δύο είναι σωστοί:

**always_comb:**
```systemverilog
always_comb begin
    match_o = (count_o == 5'd3) || (count_o == 5'd10);
end
```

**assign:**
```systemverilog
assign match_o = (count_o == 5'd3) || (count_o == 5'd10);
```

**Πλεονεκτήματα always_comb:**
- ✅ Πιο ευέλικτο για πολύπλοκη λογική (if/else, case)
- ✅ Μπορεί να έχει local variables
- ✅ Καλύτερο error checking από το synthesis tool

**Πλεονεκτήματα assign:**
- ✅ Πιο συνοπτικό για απλές εκφράσεις
- ✅ "Cleaner" για continuous assignments

Επιλέξαμε `always_comb` για συνέπεια με την άσκηση που ζητούσε "always_comb ή assign".

---

### 3. **Τι γίνεται αν load_i και en_i είναι και τα δύο 1;**

**Απάντηση:**
Η άσκηση λέει ότι **δεν πρέπει** να συμβεί αυτό.

Στο design μας:
```systemverilog
assert (!(load_i && en_i))
    else $error("counter: load_i and en_i must not be 1 at the same time");
```

Αυτό εμφανίζει **error στο simulation** αν συμβεί.

**Τι θα γινόταν χωρίς το assert;**
- Το `load_i` έχει **μεγαλύτερη προτεραιότητα**
- Θα φόρτωνε την τιμή και θα αγνοούσε το enable
- **Δεν είναι bug**, αλλά παραβιάζει το spec

---

### 4. **Εξηγήστε τη διαφορά μεταξύ blocking (=) και non-blocking (<=) assignment**

**Απάντηση:**

**Non-blocking `<=` (για always_ff):**
```systemverilog
always_ff @(posedge clk) begin
    a <= b;  // Εκτελείται στο τέλος του clock cycle
    b <= a;  // Swap - λειτουργεί σωστά!
end
```
- Όλες οι αναθέσεις γίνονται **παράλληλα**
- Προσομοιάζει το πραγματικό hardware

**Blocking `=` (για always_comb):**
```systemverilog
always_comb begin
    temp = a;
    a = b;   // Εκτελείται αμέσως
    b = temp;
end
```
- Οι αναθέσεις γίνονται **σειριακά** (σαν C/Java)

**Κανόνας:**
- **always_ff** → Χρησιμοποίησε `<=`
- **always_comb** → Χρησιμοποίησε `=`

---

### 5. **Γιατί το count_o είναι [4:0] και όχι [0:4];**

**Απάντηση:**

**[4:0] (MSB:LSB) - Το standard:**
```systemverilog
logic [4:0] count_o;
// bit 4 = MSB (Most Significant Bit)
// bit 0 = LSB (Least Significant Bit)
// Τιμές: 0 έως 31
```

**[0:4] (LSB:MSB) - Σπάνιο:**
```systemverilog
logic [0:4] count_o;
// bit 0 = MSB
// bit 4 = LSB
```

Το **[4:0]** είναι η **κοινή σύμβαση** στο SystemVerilog/Verilog.

---

### 6. **Πώς ελέγξατε ότι το testbench καλύπτει όλες τις περιπτώσεις;**

**Απάντηση:**

Δημιουργήσαμε **8 test cases** που καλύπτουν:

1. ✅ **Asynchronous reset** - Λειτουργία reset
2. ✅ **Synchronous load** - Φόρτωση τιμών (5, 10, 3)
3. ✅ **Counting με enable** - Απαρίθμηση 0→15
4. ✅ **Hold value** - Κράτημα τιμής όταν en_i=0
5. ✅ **Wrap-around** - 31→0 transition
6. ✅ **Load priority** - Έλεγχος προτεραιότητας
7. ✅ **Match signal** - Έλεγχος match_o για όλες τις τιμές
8. ✅ **Full cycle** - Πλήρης κύκλος 0→31→0

**Coverage analysis:**
- ✅ Όλα τα paths του if/else/elsif
- ✅ Όλες οι edge cases (0, 31, 3, 10)
- ✅ Όλοι οι combinations των control signals

---

### 7. **Τι είναι το DUT στο testbench;**

**Απάντηση:**

**DUT = Device Under Test**

Είναι το **module που ελέγχουμε** (counter).

```systemverilog
counter dut (
    .clk_i(clk_i),
    // ... connections
);
```

- Το testbench **δημιουργεί instance** του counter
- Το testbench **παρέχει inputs** (clk, reset, load, etc.)
- Το testbench **ελέγχει outputs** (count_o, match_o)

**Αναλογία:** Σαν unit test σε Java που δημιουργεί instance της κλάσης και ελέγχει τις μεθόδους της.

---

### 8. **Γιατί χρησιμοποιήσατε tasks (check_value, wait_clk);**

**Απάντηση:**

**Tasks = Reusable code blocks για testbenches**

**Πλεονεκτήματα:**
- ✅ **Code reuse** - Αποφεύγουμε copy-paste
- ✅ **Readability** - Ο κώδικας είναι πιο καθαρός
- ✅ **Maintainability** - Αλλαγές σε ένα μέρος

**Χωρίς task:**
```systemverilog
test_count++;
#1;
if (count_o !== expected) begin
    $display("FAILED");
    error_count++;
end
// Repeat 50+ φορές... 😩
```

**Με task:**
```systemverilog
check_value(5'd10, 1'b1, "Load value 10");
check_value(5'd3, 1'b1, "Load value 3");
// Clean! 😊
```

---

### 9. **Εξηγήστε το `$time` και τα `$display` statements**

**Απάντηση:**

**System functions για simulation:**

**`$time`:**
- Επιστρέφει το **τρέχον simulation time**
- Χρησιμοποιείται για debugging

```systemverilog
$display("[%0t ns] PASS: Test", $time);
// Output: [135 ns] PASS: Test
```

**`$display`:**
- Σαν `printf` στη C ή `System.out.println` σε Java
- Εμφανίζει μηνύματα στην κονσόλα

**Format specifiers:**
- `%0t` → Time (χωρίς leading zeros)
- `%0d` → Decimal (χωρίς leading zeros)
- `%0b` → Binary
- `%s` → String

---

### 10. **Τι άλλες δομές θα μπορούσατε να χρησιμοποιήσετε για τον έλεγχο match_o;**

**Απάντηση:**

**Τρόποι υλοποίησης:**

**1. always_comb με if/else (πιο verbose):**
```systemverilog
always_comb begin
    if (count_o == 5'd3 || count_o == 5'd10)
        match_o = 1'b1;
    else
        match_o = 1'b0;
end
```

**2. always_comb με case:**
```systemverilog
always_comb begin
    case (count_o)
        5'd3, 5'd10: match_o = 1'b1;
        default: match_o = 1'b0;
    endcase
end
```

**3. assign (αυτό που χρησιμοποιήσαμε):**
```systemverilog
always_comb begin
    match_o = (count_o == 5'd3) || (count_o == 5'd10);
end
```

**4. Continuous assign:**
```systemverilog
assign match_o = (count_o == 5'd3) || (count_o == 5'd10);
```

**Όλα συντίθενται στο ίδιο hardware!** (OR gate με comparators)

---

## Σχεδιαστικές Επιλογές - Σύνοψη

### Counter.sv

| Επιλογή | Αιτιολόγηση |
|---------|-------------|
| `always_ff` | Για ακολουθιακή λογική (με μνήμη) |
| `always_comb` | Για συνδυαστική λογική (value_check) |
| Asynchronous reset | Όπως ζητάει η άσκηση |
| Non-blocking `<=` | Σωστή πρακτική για sequential logic |
| Priority: reset>load>enable | Λογική ιεραρχία control signals |
| Assert statement | Για έλεγχο του constraint load+enable |
| 5-bit logic | Για τιμές 0-31 όπως ζητάει η άσκηση |

### Counter_tb.sv

| Επιλογή | Αιτιολόγηση |
|---------|-------------|
| 8 διαφορετικά tests | Πλήρης κάλυψη λειτουργιών |
| Task για checking | Code reuse και readability |
| Clock generator με forever | Continuous clock για simulation |
| Display με timestamps | Debugging και verification |
| Error counting | Για final report (ALL TESTS PASSED) |
| Timeout protection | Safety mechanism |

---

## Tips για την Παρουσίαση

1. **Δείξε ότι καταλαβαίνεις τη διαφορά hardware vs software:**
   - Το hardware είναι **παράλληλο** (όλα τρέχουν ταυτόχρονα)
   - Το software είναι **σειριακό** (ένα-ένα)

2. **Τόνισε τα design choices:**
   - Γιατί ασύγχρονο reset
   - Γιατί always_comb vs assign
   - Γιατί αυτή η priority

3. **Δείξε το testbench coverage:**
   - Όλες οι περιπτώσεις ελέγχονται
   - Edge cases (0, 31, 3, 10)
   - Error reporting με timestamps

4. **Αν ρωτήσει για synthesis:**
   - Το assert **δεν συντίθεται** (μόνο για simulation)
   - Το always_ff δημιουργεί **flip-flops**
   - Το always_comb δημιουργεί **combinational gates**

---

## Σύνδεσμοι με τις Σημειώσεις σου

### Module = "Hardware Function"
✅ **Το counter module είναι σαν Java class με state**

### input/output/inout
✅ **Χρησιμοποιήσαμε input και output, όχι inout**

### always_ff vs always_comb
✅ **always_ff για τον counter (με μνήμη)**
✅ **always_comb για το match_o (χωρίς μνήμη)**

### Clock edges (posedge/negedge)
✅ **posedge clk_i για το counting**
✅ **negedge rstn_i για το asynchronous reset**

### logic data type
✅ **Όλα τα signals είναι logic (μπορούν να έχουν 0, 1, x, z)**

---

## Τελική Σύνοψη

Αυτή η άσκηση σου έμαθε:
1. ✅ Πώς να σχεδιάζεις **sequential logic** (always_ff)
2. ✅ Πώς να σχεδιάζεις **combinational logic** (always_comb)
3. ✅ Πώς να φτιάχνεις **comprehensive testbench**
4. ✅ Πώς να ελέγχεις **όλες τις περιπτώσεις** ενός design
5. ✅ Πώς να γράφεις **readable και maintainable RTL code**

**Το counter είναι basic building block** - θα το συναντήσεις παντού σε digital design!

---

Καλή επιτυχία στην παρουσίαση! 🚀

