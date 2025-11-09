# ✅ CHECKLIST ΓΙΑ ΠΑΡΑΔΟΣΗ ΕΡΓΑΣΙΑΣ

## 📋 Τι ΠΡΕΠΕΙ να Παραδώσεις (από την Εκφώνηση)

### 1. System Verilog Files (.sv)

#### Design Files (RTL):
- [ ] **filter_daq.sv** - Top module (με interface comments ✅)
- [ ] **synchronizer.sv** - Synchronizer module
- [ ] **shift_register.sv** - Shift register 3 θέσεων
- [ ] **median_filter.sv** - Median filter
- [ ] **fsm_wr.sv** - FSM για write στη BRAM
- [ ] **fsm_rd.sv** - FSM για read & average
- [ ] **bram_model.sv** ή BRAM IP files (αν χρειάζεται)

#### Testbench Files:
- [ ] **filter_daq_tb.sv** - Testbench με assertions ✅

**Σημείωση:** ΟΧΙ Vivado project files!

---

### 2. Αναφορά (PDF)

#### Δομή Αναφοράς:

##### 📄 Section 1: Εισαγωγή
- [ ] Περιγραφή του συστήματος
- [ ] Block diagram (όπως στην εκφώνηση)
- [ ] Σκοπός της εργασίας

##### 📄 Section 2: Σχεδιαστικές Επιλογές
- [ ] **Synchronizer:**
  - Γιατί χρειάζεται (metastability)
  - 2-stage synchronizer implementation
  
- [ ] **Valid-Data Window Protocol:**
  - Γιατί ΟΧΙ synchronizer στο data_i
  - Timing requirements (T_SETUP, T_HOLD)
  - Timing diagram με real numbers
  - Control vs Data signals
  
- [ ] **Median Filter:**
  - Αλγόριθμος (sorting network)
  - Γιατί 3 θέσεις
  - Latency (1 cycle)
  
- [ ] **FSM Design:**
  - State diagrams για fsm_wr και fsm_rd
  - State transitions
  - Timing (πόσα cycles)
  
- [ ] **BRAM Configuration:**
  - Dual-port
  - 8x16-bit
  - Port A για write, Port B για read

**ΣΗΜΑΝΤΙΚΟ:** 
- ✅ Επαρκή σχόλια για τις σχεδιαστικές επιλογές
- ❌ ΜΗΝ συμπεριλάβεις ολόκληρο κώδικα RTL
- ✅ Μόνο τμήματα κώδικα αν σχολιάζεις κάτι συγκεκριμένο

##### 📄 Section 3: Αποτελέσματα Προσομοίωσης
- [ ] **Waveforms:**
  - Synchronizer operation
  - Shift register loading
  - Median calculation
  - BRAM write sequence
  - BRAM read & average calculation
  
- [ ] **Test Results:**
  - Input data: {1500, 100, 10, 40000, 300, 1100, 35000, 2000}
  - Median values calculated
  - Average calculation
  - Verification: Expected vs Actual
  - PASS/FAIL status
  
- [ ] **Assertions Output:**
  - FSM state transitions verified
  - Protocol compliance checked
  - (BONUS: Median values verified)

##### 📄 Section 4: Αποτελέσματα Logic Synthesis
- [ ] **Resource Utilization:**
  - LUTs used
  - FFs used
  - BRAM blocks used
  - DSP blocks (if any)
  
- [ ] **Timing Report:**
  - Maximum clock frequency achieved
  - Critical path
  - Setup/Hold time margins
  
- [ ] **Power Estimation** (optional)

##### 📄 Section 5: Συμπεράσματα
- [ ] Αξιολόγηση σχεδιαστικών επιλογών
- [ ] Trade-offs (π.χ. resource vs latency)
- [ ] Επίτευξη στόχων εκφώνησης
- [ ] Προτάσεις βελτιώσεων (optional)

---

## 🎁 BONUS Points (+0.5)

Από την εκφώνηση:
```
"Για bonus +0.5 να ελέγχει το testbench και την τιμή 
median που παράγει το φίλτρο και να βάζει κατάλληλα 
μηνύματα στην κονσόλα"
```

### Πώς να το κάνεις:

Στο `filter_daq_tb.sv`, πρόσθεσε:

```systemverilog
// Expected median values (calculated manually)
int expected_median[8] = '{
    100,    // median of {1500, 100, 10}
    100,    // median of {100, 10, 40000}
    300,    // median of {10, 40000, 300}
    1100,   // median of {40000, 300, 1100}
    1100,   // median of {300, 1100, 35000}
    2000,   // median of {1100, 35000, 2000}
    5000,   // median of {35000, 2000, 5000}
    5000    // median of {2000, 5000, 15000}
};

int median_index = 0;

// Check median values
always @(posedge clk) begin
    if (dut.median_valid) begin
        if (dut.median_data == expected_median[median_index]) begin
            $display("✅ Time=%0t: Median[%0d] CORRECT = %0d", 
                     $time, median_index, dut.median_data);
        end else begin
            $error("❌ Time=%0t: Median[%0d] WRONG! Expected=%0d, Got=%0d",
                   $time, median_index, 
                   expected_median[median_index], dut.median_data);
        end
        median_index++;
    end
end
```

- [ ] Υλοποιήθηκε median checking
- [ ] Κατάλληλα μηνύματα στην κονσόλα (✅/❌)
- [ ] Αναφορά στο PDF ότι υλοποιήθηκε το bonus

---

## 🗑️ Τι ΔΕΝ Χρειάζεται να Παραδώσεις

### Αρχεία που Δημιουργήθηκαν για Εκπαιδευτικούς Λόγους:

```
❌ INTERFACE_SPEC.md                    (bonus - industry practice)
❌ explanation.md                       (για μάθηση)
❌ Timing_Analysis_*.md                 (για κατανόηση)
❌ Metastability_Reality.md             (για εξήγηση)
❌ Contract_Definition_*.md             (για reference)
❌ filter_daq_tb_protocol_violation.sv  (educational testbench)
❌ *.v files (αν υπάρχουν - μόνο .sv!)
```

**Αυτά μπορείς να τα διατηρήσεις για δική σου χρήση, αλλά ΔΕΝ τα παραδίδεις!**

---

## 📦 Πώς να Πακετάρεις την Εργασία

### 1. Δημιούργησε Φάκελο:
```
lab_2_submission/
├── design/
│   ├── filter_daq.sv
│   ├── synchronizer.sv
│   ├── shift_register.sv
│   ├── median_filter.sv
│   ├── fsm_wr.sv
│   ├── fsm_rd.sv
│   └── bram_model.sv (αν υπάρχει)
│
├── testbench/
│   └── filter_daq_tb.sv
│
└── report.pdf
```

### 2. Έλεγξε:
- [ ] Όλα τα .sv files έχουν επαρκή σχόλια
- [ ] Το testbench έχει assertions
- [ ] (Bonus) Το testbench ελέγχει median values
- [ ] Το PDF έχει όλες τις sections
- [ ] ΟΧΙ Vivado project files
- [ ] ΟΧΙ .md files (εκτός αν τα θες για backup)

### 3. Συμπίεσε:
```
lab_2_submission.zip
```

### 4. Email:
```
To: evlog@di.uoa.gr
Subject: Lab 2 Submission - [Όνομά σου]
Attachment: lab_2_submission.zip
```

---

## ✅ Final Checklist

### Πριν την Παράδοση:

#### Code Quality:
- [ ] Όλα τα modules κάνουν compile χωρίς errors
- [ ] Το testbench τρέχει και βγάζει "TEST PASSED!"
- [ ] Τα assertions δεν βγάζουν $error
- [ ] Όλα τα files έχουν header comments
- [ ] Όλα τα files έχουν `timescale 1ns/1ps

#### Αναφορά:
- [ ] Όλες οι sections συμπληρωμένες
- [ ] Waveforms από simulation
- [ ] Timing diagrams (μπορείς να πάρεις από explanation.md!)
- [ ] Resource utilization από synthesis
- [ ] ΟΧΙ ολόκληρος RTL κώδικας
- [ ] Saved ως PDF

#### Πακετάρισμα:
- [ ] Όλα τα απαραίτητα .sv files
- [ ] report.pdf
- [ ] ΟΧΙ Vivado project files
- [ ] ΟΧΙ .md files (εκτός αν θες για backup)
- [ ] Συμπιεσμένο σε .zip

#### Email:
- [ ] Σωστός παραλήπτης (evlog@di.uoa.gr)
- [ ] Σωστό subject
- [ ] Attachment attached!
- [ ] **ΠΡΟ της προθεσμίας** (Τετάρτη 5/11/2025)

---

## 💡 Tips για Καλή Βαθμολογία

### 1. Σχόλια στον Κώδικα:
```systemverilog
// ✅ ΚΑΛΟ σχόλιο:
// Synchronizer: Converts async data_av_ai to sync data_av_sync
// Uses 2-stage flip-flop to prevent metastability
// Latency: 2 clock cycles

// ❌ ΚΑΚΟ σχόλιο:
// This is a synchronizer
```

### 2. Στην Αναφορά:
- ✅ Εξήγησε το ΓΙΑΤΙ, όχι μόνο το ΤΙ
- ✅ Χρησιμοποίησε diagrams (timing, state, block)
- ✅ Αναφέρε trade-offs (γιατί αυτή η επιλογή vs άλλες)
- ✅ Δείξε ότι καταλαβαίνεις τα concepts (metastability, CDC, etc.)

### 3. Testbench:
- ✅ Χρησιμοποίησε τα data από την εκφώνηση
- ✅ Έχε assertions για FSM states
- ✅ (Bonus) Έλεγξε median values
- ✅ Clear $display messages
- ✅ PASS/FAIL indication

---

## 🎯 Τελικό Checklist - Ημέρα Παράδοσης

### Morning Of:
- [ ] Τελευταίο compile check
- [ ] Τελευταία simulation
- [ ] PDF ανοίγει σωστά
- [ ] ZIP δεν είναι κατεστραμμένο

### Before Sending:
- [ ] Έλεγξε email address (evlog@di.uoa.gr)
- [ ] Έλεγξε attachment
- [ ] Έλεγξε ημερομηνία (πριν 5/11/2025)
- [ ] **SEND!**

### After Sending:
- [ ] Κράτησε backup!
- [ ] Κράτησε email confirmation
- [ ] 🎉 Τέλος!

---

## 📚 Resources που Βοηθούν

### Για την Αναφορά:
```
✅ explanation.md        - Concepts & theory
✅ filter_daq.sv         - Implementation details  
✅ Timing diagrams       - Από explanation.md
✅ State diagrams        - Φτιάξτα από το FSM code
```

### Για Waveforms:
```
✅ Vivado simulator      - Για screenshots
✅ GTKWave (αν χρειάζεται)
```

### Για Synthesis:
```
✅ Vivado synthesis      - Resource utilization
✅ Timing reports        - Max frequency
```

---

## 🎓 Σημείωση

Το **INTERFACE_SPEC.md** και τα άλλα .md files που δημιούργησα είναι:
- 🎁 **BONUS** - Industry best practices
- 📚 **EDUCATIONAL** - Για να καταλάβεις τα concepts
- 📖 **REFERENCE** - Για την αναφορά σου

**Μπορείς να τα χρησιμοποιήσεις ως reference, αλλά ΔΕΝ τα παραδίδεις!**

**Καλή επιτυχία!** 🚀

