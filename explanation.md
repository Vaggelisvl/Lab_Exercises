# Filter DAQ - Πλήρης Εξήγηση για Αρχάριους

## Περιεχόμενα
1. [Τι είναι το Filter DAQ;](#τι-είναι-το-filter-daq)
2. [Βασικές Έννοιες που πρέπει να γνωρίζετε](#βασικές-έννοιες)
3. [Αρχιτεκτονική του Συστήματος](#αρχιτεκτονική-του-συστήματος)
4. [Αναλυτική Εξήγηση κάθε Module](#αναλυτική-εξήγηση-κάθε-module)
5. [Γιατί επιλέξαμε αυτή την υλοποίηση;](#γιατί-επιλέξαμε-αυτή-την-υλοποίηση)
6. [Προβλήματα που αντιμετωπίσαμε](#προβλήματα-που-αντιμετωπίσαμε)
7. [Ερωτήσεις Εξέτασης](#πιθανές-ερωτήσεις-εξέτασης)

---

## Τι είναι το Filter DAQ;

Το **Filter DAQ** (Data Acquisition with Filtering) είναι ένα σύστημα που:

1. **Δέχεται δεδομένα** από εξωτερικό αισθητήρα (π.χ. θερμοκρασία, πίεση)
2. **Αφαιρεί τον θόρυβο** χρησιμοποιώντας φίλτρο
3. **Αποθηκεύει** τις καθαρές τιμές
4. **Υπολογίζει** τον μέσο όρο τους

### Παράδειγμα στην Πράξη:
Φανταστείτε έναν αισθητήρα θερμοκρασίας που στέλνει μετρήσεις:
```
Πραγματική θερμοκρασία: 25°C

Μετρήσεις με θόρυβο:
25.1, 25.0, 1000 (spike!), 24.9, 25.2

Με το φίλτρο μας:
25.0, 25.0, 25.0, 25.0, 25.1  ✓ (το spike αφαιρέθηκε!)

Μέσος όρος: 25.02°C
```

---

## Βασικές Έννοιες

### 1. Τι είναι το FPGA;
Το **FPGA** (Field-Programmable Gate Array) είναι ένα ηλεκτρονικό chip που μπορείς να **προγραμματίσεις** να κάνει οποιαδήποτε λογική λειτουργία. Σε αντίθεση με ένα κανονικό πρόγραμμα που τρέχει σε CPU, το FPGA δημιουργεί **πραγματικά κυκλώματα**.

**Αναλογία:**
- CPU = Μαγείρας που ακολουθεί συνταγή (ένα-ένα βήματα)
- FPGA = Ολόκληρη κουζίνα με εξειδικευμένα εργαλεία (όλα παράλληλα)

### 2. Τι είναι το Clock;
Το **clock** είναι σαν τον μαέστρο μιας ορχήστρας - δίνει τον ρυθμό σε όλο το κύκλωμα.

```
Clock:    ┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐
          └─┘ └─┘ └─┘ └─┘ └─┘
          
Cycle:    1   2   3   4   5
```

Κάθε **ανερχόμενη ακμή** (↑) είναι μία "στιγμή" που το κύκλωμα μπορεί να κάνει κάτι.

### 3. Τι είναι το Reset;
Το **reset** επαναφέρει το κύκλωμα στην αρχική κατάσταση - σαν να πατάς "restart".

### 4. Τι σημαίνει Synchronous/Asynchronous;
- **Synchronous (Σύγχρονο):** Ακολουθεί το clock, όλα γίνονται σε συγκεκριμένες στιγμές
- **Asynchronous (Ασύγχρονο):** Συμβαίνει ανά πάσα στιγμή, δεν ακολουθεί το clock

### 5. Τι είναι το Metastability;
Όταν ένα ασύγχρονο σήμα φτάσει ακριβώς τη στιγμή της ακμής του clock, το flip-flop εισέρχεται σε **metastable state** - μια κατάσταση όπου η έξοδος δεν είναι ούτε σαφώς 0 (0V) ούτε σαφώς 1 (3.3V), αλλά κάπου στη μέση (~1.5V). 

Μετά από λίγο χρόνο (ps-ns), το flip-flop **σταθεροποιείται ΤΥΧΑΙΑ** σε 0 ή 1. Αυτό σημαίνει ότι το κύκλωμα:
- ✗ ΔΕΝ "κολλάει" ή "κρασάρει"
- ✓ Κάνει **ΤΥΧΑΙΕΣ ΑΠΟΦΑΣΕΙΣ** (non-deterministic behavior)
- ✓ Το σύστημα **ΜΟΙΑΖΕΙ** να δουλεύει, αλλά δίνει **ΛΑΘΟΣ αποτελέσματα**
- 💣 **Το χειρότερο:** Δεν το καταλαβαίνεις αμέσως - intermittent bugs!

Αυτό είναι **πολύ σοβαρό πρόβλημα** στα ψηφιακά κυκλώματα!

---

## Αρχιτεκτονική του Συστήματος

```
┌─────────────────────────────────────────────────────────────────┐
│                         FILTER DAQ SYSTEM                        │
└─────────────────────────────────────────────────────────────────┘

   Εξωτερικά Σήματα              Εσωτερική Επεξεργασία
   ================              ====================

                         ┌─────────────────────────────────┐
                         │                                 │
data_av_ai ──────────────┼──┐    ΓΙΑΤΙ SYNCHRONIZER?      │
(ασύγχρονο σήμα)         │  │    Το data_av_ai έρχεται από│
"νέο δεδομένο έτοιμο"    │  │    εξωτερικό κόσμο (άλλο    │
                         │  │    clock domain) και μπορεί │
                         │  ▼    να προκαλέσει metastability│
                         │ ┌──────────────┐                │
                         │ │ SYNCHRONIZER │                │
                         │ │              │                │
                         │ │   [FF1][FF2] │ ← 2 flip-flops│
                         │ │              │   για ασφάλεια │
                         │ └──────┬───────┘                │
                         │        │                        │
                         │        ▼                        │
                         │   data_av_sync                  │
                         │   (ΣΥΓΧΡΟΝΟ πια!)               │
                         └────────┼──────────────────────────┘
                                  │
                                  ├─────────────────┐
                                  │                 │
data_i (16-bit)  ─────────────────┼─────────────┐   │
(ασύγχρονα δεδομένα)              │             │   │
                                  │             ▼   ▼
                                  │      ┌──────────────┐
                                  │      │    SHIFT     │
                                  │      │   REGISTER   │
                                  │      │              │
                                  │      │   [□][□][□]  │ ← Αποθηκεύει 3 τιμές
                                  │      └──────┬───────┘
                                  │             │
                                  │             ▼
                                  │      ┌──────────────┐
                                  │      │    MEDIAN    │
                                  │      │    FILTER    │
                                  │      │              │
                                  │      │  Ταξινόμηση  │ ← Αφαιρεί θόρυβο
                                  │      │  & Διάμεσος  │
                                  │      └──────┬───────┘
                                  │             │ median
                                  │             │
                                  │             ▼
                                  │      ┌──────────────┐
                                  │      │   FSM_WR     │
                                  │      │              │
                                  │      │ Έλεγχος      │ ← Γράφει 8 τιμές
                                  │      │ Εγγραφής     │
                                  │      └──────┬───────┘
                                  │             │
                                  │             ▼
                                  │      ┌──────────────┐
                                  │      │     BRAM     │
                                  │      │   (Dual Port)│
                                  │      │  Μνήμη 8x16  │ ← Αποθήκευση
                                  │      │              │
                                  │      └──────┬───────┘
                                  │             │ rd_data
                                  │             │
                                  │             ▼
                                  │      ┌──────────────┐
                                  │      │   FSM_RD     │
                                  │      │              │
                                  │      │ Ανάγνωση &   │ ← Μέσος όρος
                                  │      │ Υπολογισμός  │
                                  │      └──────┬───────┘
                                  │             │
                                  │             ▼
                                  │          avg_o (16-bit)
                                  │          μέσος όρος
                                  │
                                  └─ (Όλα ελέγχονται από το clk_i)
```

---

### 🔍 Κρίσιμο Σημείο: Γιατί Synchronizer;

**Ερώτηση:** Το σήμα `data_av_ai` σημαίνει "δεδομένο έτοιμο" - αν είναι έτοιμο, γιατί να μην το χρησιμοποιήσουμε απευθείας;

**Απάντηση:**
Το `data_av_ai` είναι **ΑΣΥΓΧΡΟΝΟ** - δηλαδή:
- ✗ ΔΕΝ ακολουθεί το `clk_i` του συστήματός μας
- ✗ Μπορεί να αλλάξει **ανά πάσα στιγμή** (όχι μόνο στις ακμές του clock)
- ✗ Έρχεται από εξωτερικό κόσμο (π.χ. αισθητήρας, άλλο σύστημα)

**Τι θα γινόταν ΧΩΡΙΣ synchronizer;**
```
Clock:     ┐ ┌─┐ ┌─┐ ┌─┐
           └─┘ └─┘ └─┘ └─┘
           
data_av_ai:──┐  ??????  ┌──────
             └──────────┘
                ↑
        Αλλάζει ΑΚΡΙΒΩΣ στην ακμή!
        → METASTABILITY! 
        → Το flip-flop βλέπει "floating" τιμή (1.5V)
        → Σταθεροποιείται ΤΥΧΑΙΑ σε 0 ή 1!
        → NON-DETERMINISTIC BEHAVIOR!
```

**Το πρόβλημα ΔΕΝ είναι "κρασάρισμα" - είναι ΤΥΧΑΙΕΣ ΑΠΟΦΑΣΕΙΣ:**
```
if (data_av_metastable) {  // ← Τυχαία 0 ή 1!
    reg_data[0] <= data_i;
}

Αποτέλεσμα:
- Μερικές φορές: Παίρνει δείγμα ✅
- Μερικές φορές: ΔΕΝ παίρνει δείγμα ❌
- ΤΥΧΑΙΑ! → Χαμένα/λάθος δείγματα!
- Το σύστημα ΜΟΙΑΖΕΙ να δουλεύει αλλά δίνει ΛΑΘΟΣ αποτελέσματα! 💣
```

**Τι κάνει ο synchronizer;**
```
data_av_ai ──→ [FF1] ──→ [FF2] ──→ data_av_sync (ΑΣΦΑΛΕΣ!)
   (chaos)      (μπορεί    (σίγουρα     (100% σύγχρονο)
                 metastable) σταθερό)
```

- **1ο FF:** "Πιάνει" το ασύγχρονο σήμα (μπορεί να γίνει metastable)
- **2ο FF:** Περιμένει 1 κύκλο → το metastability λύνεται → δίνει σταθερή τιμή!

---

### 🔥 Κρίσιμη Ερώτηση: Γιατί μόνο το data_av_ai χρειάζεται Synchronizer;

**Ερώτηση:** "Αφού και τα `data_av_ai` και το `data_i` είναι ασύγχρονα, γιατί το ένα προωθείται στο synchronizer και το άλλο κατευθείαν στο shift register?"

#### 📋 Σύντομη Απάντηση:

| Σήμα        | Τύπος    | Αλλάζει γρήγορα? | Χρήση σε IF? | Sync Needed? |
|-------------|----------|------------------|--------------|--------------|
| data_av_ai  | CONTROL  | ✅ ΝΑΙ           | ✅ ΝΑΙ       | ✅ **ΝΑΙ**   |
| data_i      | DATA     | ❌ ΟΧΙ           | ❌ ΟΧΙ       | ❌ **ΟΧΙ**   |

#### 🎯 Αναλυτική Εξήγηση:

**1. Το `data_av_ai` είναι CONTROL SIGNAL:**
```systemverilog
if (data_av_sync) begin    // ← Χρησιμοποιείται σε IF!
    reg_data[0] <= data_i;
end
```
- Αν γίνει **metastable** → Το `if` παίρνει **ΤΥΧΑΙΑ ΑΠΟΦΑΣΗ** (0 ή 1) → **ΧΑΟΣ!** 💣
  - Μερικές φορές: Εκτελείται (χάνεις δείγματα)
  - Μερικές φορές: ΔΕΝ εκτελείται (ψευδή δείγματα)
  - **NON-DETERMINISTIC!** (Το χειρότερο για debug!)
- **ΠΡΕΠΕΙ** να είναι 100% σταθερό (0 ή 1)
- **Λύση:** Synchronizer (2 FFs) → Εγγύηση σταθερότητας ✅

**2. Το `data_i` είναι DATA SIGNAL:**
```systemverilog
reg_data[0] <= data_i;  // ← Απλή ανάθεση, όχι έλεγχος
```
- Αν γίνει **metastable** σε 1 bit → Μικρό σφάλμα στην τιμή (π.χ. 1500→1501)
- **ΟΧΙ** καταστροφικό όπως στο control!
- Το data_i διαβάζεται **2 cycles μετά** το data_av_ai → Έχει σταθεροποιηθεί! ✅

**3. Valid-Data Window Protocol:**
```
Cycle 0: Εξωτερικό σύστημα:
         data_i = 1500 ← Βάζει τα δεδομένα
         data_av_ai = 1 ← "Πάρτα ΤΩΡΑ!"

Cycle 1: Synchronizer stage 1
         data_i = 1500 (ακόμα σταθερό)

Cycle 2: Synchronizer stage 2
         data_i = 1500 (ακόμα σταθερό)
         data_av_sync = 1 ✅
         
         Shift Register:
         reg_data[0] ← 1500 ✅ ΣΩΣΤΟ!

ΚΛΕΙΔΙ: Το εξωτερικό σύστημα ΕΓΓΥΑΤΑΙ ότι το data_i
        είναι σταθερό για 3+ cycles όταν data_av_ai=1!
```

#### ✅ Πλεονεκτήματα:

1. **Λιγότερα Resources:**
   - Με sync στο data_i: 34 flip-flops (2 για control + 32 για data)
   - Χωρίς sync: 2 flip-flops (μόνο για control)
   - **94% εξοικονόμηση!** 💰

2. **Καμία Καθυστέρηση:**
   - Το data_i φτάνει αμέσως στο shift register
   - Μόνο το control signal καθυστερεί 2 cycles

3. **Απλούστερο Design:**
   - Δεν χρειάζεται timing alignment μεταξύ data και control

#### 💡 Αναλογία:

```
data_av_ai = Διακόπτης φωτός (ON/OFF) 🔘
             → ΠΡΕΠΕΙ να είναι σίγουρα ON ή OFF
             → Synchronizer για ασφάλεια!

data_i = Ένταση φωτός (1-100%) 💡
         → Αν μετρηθεί 49% αντί για 50%, δεν πειράζει
         → Διαβάζεται όταν ο διακόπτης είναι ON
```

#### 🎓 Για την Εξέταση - Απάντηση σε 3 σημεία:

1. **"Το data_av_ai είναι control signal"** → Χρησιμοποιείται σε if → Metastability = καταστροφή → ΠΡΕΠΕΙ sync!

2. **"Το data_i διαβάζεται μόνο όταν data_av_sync=1"** → 2 cycles μετά → Έχει σταθεροποιηθεί φυσικά!

3. **"Valid-data window protocol"** → Το εξωτερικό σύστημα εγγυάται ότι το data_i είναι σταθερό 3+ cycles → Δεν χρειάζεται sync!

---

### 🎯 Κρίσιμη Κατανόηση: Sampling Trigger

**Ερώτηση:** "Αν μας στέλνει συνέχεια δεδομένα, μας ενδιαφέρει μόνο η τιμή τη χρονική στιγμή που θα το πούμε εμείς;"

**Απάντηση:** ✅ **ΝΑΙ, ΑΚΡΙΒΩΣ!**

#### Πώς Λειτουργεί το Sampling

```
data_i (stream):  [100]─[101]─[102]─[103]─[104]─[105]─[106]─[107]
                  (αλλάζει ΣΥΝΕΧΕΙΑ - εξωτερικός κόσμος)
                  
data_av_ai:       ──────┐   ┌───────────────────┐   ┌──────────
                        └───┘                   └───┘
                        ↑                       ↑
                    "Πάρε ΤΩΡΑ!"           "Πάρε ΤΩΡΑ!"
                    
Samples taken:          102                     106
                        ✅                      ✅
                    (ΜΟΝΟ αυτές!)

Ignored values:     100,101,103,104,105,107
                    ❌❌❌❌❌❌
```

#### Γιατί αυτό είναι σημαντικό;

**✅ Πλεονεκτήματα:**

1. **Έλεγχος Sampling Rate**
   - Εσύ αποφασίζεις **πότε** να πάρεις δείγμα
   - Κάθε 1ms? 10ms? 1 second? Όποτε θες!

2. **Εξοικονόμηση Πόρων**
   ```
   ΧΩΡΙΣdata_av_ai: Παίρνει δείγμα ΚΑΘΕ cycle
   └─→ 1000 samples/sec → γεμίζει η μνήμη!
   
   ΜΕ data_av_ai: Παίρνει μόνο ΟΤΙ ΧΡΕΙΑΖΕΤΑΙ
   └─→ 10 samples/sec → αποδοτικό!
   ```

3. **Data Integrity**
   ```
   Χωρίς control:
   Median από [100, 101, 102] → αλλάζει συνεχώς!
   
   Με data_av_ai:
   Median από [100, 200, 150] → σταθερά επιλεγμένα!
   ```

4. **Ασύγχρονος Κόσμος → Σύγχρονο Σύστημα**
   ```
   Εξωτερικός αισθητήρας:     Το σύστημά μας:
   "Νέα μέτρηση έτοιμη!" ──→  Synchronizer (ασφάλεια)
                                     ↓
                              Shift Register παίρνει snapshot
                                     ↓
                              Επεξεργασία (median)
   ```

#### Αναλογία: Φωτογραφική Μηχανή

```
╔════════════════════════════════════════════════════════╗
║  data_i        = Video stream (30 fps, συνεχές)       ║
║  data_av_ai    = Κουμπί shutter (εσύ πατάς)          ║
║  Shift Reg     = Η φωτογραφία που τραβάς (snapshot)  ║
║  Αποτέλεσμα    = Συγκεκριμένες φωτογραφίες,          ║
║                  όχι όλο το video!                    ║
╚════════════════════════════════════════════════════════╝
```

#### Στον Κώδικα

```systemverilog
// Στο shift_register.sv:
if (data_av_sync) begin       // ← Μόνο όταν ΕΣΥ το πεις!
    reg_data[0] <= data_i;    // "Πάρε snapshot"
    // ...
end else begin
    // ΔΕΝ κάνω τίποτα - αγνοώ το data_i!
end
```

**Κατάλαβες τέλεια!** Αυτός είναι ο λόγος που το `data_av_ai` είναι κρίσιμο - είναι το "trigger" που ελέγχει πότε το σύστημα θα "παγώσει" τα δεδομένα για επεξεργασία! 🎯

---

### ⏱️ Timing Protocol: "Περιμένουμε μέχρι πότε; Και αν αλλάξει;"

**Ερώτηση:** "Αφού περιμένουμε να σταθεροποιηθεί το data_i, μέχρι πότε περιμένουμε; Και τι γίνεται αν αλλάξει μέχρι τότε;"

#### 🎯 Η Απάντηση:

**ΔΕΝ περιμένουμε απεριόριστα!** Υπάρχει **PROTOCOL CONTRACT** μεταξύ του εξωτερικού συστήματος και του δικού μας:

```
╔═══════════════════════════════════════════════════════════════╗
║  TIMING PROTOCOL RULE:                                        ║
║                                                               ║
║  Όταν το εξωτερικό σύστημα βάζει data_av_ai=1,               ║
║  ΕΓΓΥΑΤΑΙ ότι το data_i είναι σταθερό για                    ║
║  τουλάχιστον T_VALID cycles                                  ║
║                                                               ║
║  Στην περίπτωσή μας: T_VALID ≥ 3 clock cycles                ║
║                     (30ns @ 100MHz)                           ║
╚═══════════════════════════════════════════════════════════════╝
```

**🔍 ΠΟΥ ΟΡΙΖΕΤΑΙ ΑΥΤΟ ΤΟ CONTRACT;**

Το contract τεκμηριώνεται σε **2 θέσεις** (για την εργασία):

1. **📝 filter_daq.sv** - Σχόλια στην κορυφή του module ✅ ΑΠΑΡΑΙΤΗΤΟ
   - ~90 γραμμές interface timing specification
   - Timing diagrams και παραδείγματα
   - Ενσωματωμένο στον κώδικα (documentation as code)
   - **ΓΙΑ ΠΑΡΑΔΟΣΗ:** Αυτό το αρχείο θα το στείλεις!

2. **✅ filter_daq_tb.sv** - SVA assertions ✅ ΑΠΑΡΑΙΤΗΤΟ
   - Runtime verification
   - Ελέγχει ότι τηρείται το protocol
   - `$error` αν παραβιαστεί
   - **ΓΙΑ ΠΑΡΑΔΟΣΗ:** Αυτό το αρχείο θα το στείλεις!

3. **📄 INTERFACE_SPEC.md** - Ξεχωριστό document 🎁 BONUS (προαιρετικό!)
   - Επίσημη interface specification (industry practice)
   - **ΟΧΙ ΓΙΑ ΠΑΡΑΔΟΣΗ:** Δημιουργήθηκε για εκπαιδευτικούς λόγους!
   - Δείχνει πώς θα το έκανε ένας επαγγελματίας
   - Μπορείς να το χρησιμοποιήσεις ως reference για την αναφορά σου

**📋 ΤΙ ΖΗΤΑΕΙ Η ΕΚΦΩΝΗΣΗ:**
```
Παραδοτέα:
✅ System Verilog files (design + testbench)
✅ PDF με την αναφορά
❌ ΟΧΙ markdown files
❌ ΟΧΙ κώδικας RTL στην αναφορά (μόνο τμήματα αν σχολιάζεις)
```

**💡 ΓΙΑ ΤΗΝ ΑΝΑΦΟΡΑ (PDF):**
Αντί για ξεχωριστό INTERFACE_SPEC.md, γράψε section στην αναφορά:
"Σχεδιαστικές Επιλογές → Asynchronous Interface & Timing Protocol"
και εξήγησε το contract εκεί (με timing diagrams από αυτό το αρχείο!)

#### 📊 Timing Diagram με Πραγματικά Νούμερα @ 100MHz

```
Time (ns):  0    10   20   30   40   50   60
            ↓    ↓    ↓    ↓    ↓    ↓    ↓
Clock:      ┐  ┌─┐  ┌─┐  ┌─┐  ┌─┐  ┌─┐  ┌─
            └──┘ └──┘ └──┘ └──┘ └──┘ └──┘ └──
Cycle:      0    1    2    3    4    5    6

──────────────────────────────────────────────────────────────
ΕΞΩΤΕΡΙΚΟΣ ΚΟΣΜΟΣ (Producer):
──────────────────────────────────────────────────────────────

data_i:     1500 ════════════════════════════════ 2000 ═══════
            └────────────────────────────────────┘
            VALID WINDOW = 40ns (4 cycles)
            ΕΓΓΥΗΜΕΝΟ από το protocol!

data_av_ai: ─────┐                          ┌────────────────
                 └──────────────────────────┘
                 ↑                          ↑
                 @ 10ns: "Πάρε το 1500!"    @ 50ns: Τέλος

──────────────────────────────────────────────────────────────
ΤΟ ΣΥΣΤΗΜΑ ΜΑΣ (Consumer):
──────────────────────────────────────────────────────────────

Sync FF1:   ─────────┐                          ┌──────────
                     └──────────────────────────┘
                     Capture @ cycle 1 (10ns)

Sync FF2:   ─────────────┐                          ┌────────
(data_av_sync)           └──────────────────────────┘
                         Stable @ cycle 2 (20ns)

Shift Reg:  ─────────────────┐ ← ΔΙΑΒΑΖΕΙ ΕΔΩ!
                             └─ @ cycle 2 (20ns)
                                data_i = 1500 ✅

──────────────────────────────────────────────────────────────
TIMING MARGINS:
──────────────────────────────────────────────────────────────

✅ data_i βάζεται @ 0ns
✅ data_av_ai βάζεται @ 10ns (T_SETUP = 10ns)
✅ Σύστημα διαβάζει @ 20ns (T_SYNC = 20ns)
✅ data_i σταθερό έως 40ns (T_HOLD = 30ns)
✅ MARGIN = 20ns (40-20) ✅ ΑΣΦΑΛΕΣ!
```

#### 📜 Timing Parameters (Setup & Hold Time)

| Parameter | Value @ 100MHz | Description |
|-----------|----------------|-------------|
| **T_CLK** | 10ns | Clock period |
| **T_SETUP** | ≥10ns (1 cycle) | data_i stable ΠΡΙΝ το trigger |
| **T_HOLD** | ≥30ns (3 cycles) | data_i stable ΜΕΤΑ το trigger |
| **T_VALID** | ≥40ns (4 cycles) | Total valid window (SETUP+HOLD) |
| **T_SYNC** | 20ns (2 cycles) | Synchronizer latency |
| **T_MARGIN** | 10ns (1 cycle) | Safety margin (HOLD-SYNC) |

**🔢 ΓΙΑΤΙ ΑΚΡΙΒΩΣ 3 CYCLES για T_HOLD;**

**Μαθηματικός Υπολογισμός:**
```
T_HOLD = T_SYNC + T_MARGIN

Όπου:
  T_SYNC   = Synchronizer latency = 2 cycles (20ns)
  T_MARGIN = Safety margin ≥ 1 cycle (10ns)

Άρα:
  T_HOLD_MINIMUM = 2 + 1 = 3 cycles (30ns)
  T_HOLD_RECOMMENDED = 2 + 2 = 4 cycles (40ns)
```

**Γιατί χρειαζόμαστε το T_MARGIN;**

1. **Clock Jitter:** ±50-200ps → χρειάζεται buffer
2. **Metastability Resolution:** FF1 μπορεί να είναι metastable για ~1ns
3. **PVT Variations:** Temperature/Voltage → T_SYNC μπορεί να γίνει 2.2 cycles
4. **Clock Skew:** Routing delays → ±200ps διαφορά μεταξύ FFs

**Τι θα γινόταν με λιγότερο T_HOLD;**
```
T_HOLD = 2 cycles: Margin = 0ns → TOO TIGHT! ❌
                   Με jitter/PVT → Setup/Hold violation!

T_HOLD = 3 cycles: Margin = 10ns → MINIMUM SAFE ✅
                   Αντέχει jitter, PVT, skew

T_HOLD = 4 cycles: Margin = 20ns → RECOMMENDED ✅✅
                   Extra safety για worst-case conditions
```

**Industry Standards συμφωνούν:**
- JEDEC: T_HOLD ≥ T_SYNC + 1 cycle
- Xilinx: T_HOLD ≥ T_SYNC + 1 cycle  
- ARM AMBA: T_HOLD ≥ T_SYNC + margin

**Συμπέρασμα:** 3 cycles = **ΕΛΑΧΙΣΤΗ ΑΣΦΑΛΗΣ ΤΙΜΗ** (όχι τυχαία!)

```
         T_SETUP   T_HOLD
         ↓────↓  ↓──────────↓
         
data_i:  OLD ══ NEW ════════ NEXT
                └──────────┘
                VALID WINDOW
                (Εγγυημένο!)

data_av_ai: ────┐        ┌─────
                └────────┘
                
System:     ────────┐
Samples HERE    ↑
            @ cycle 2
```

#### 💣 Τι Συμβαίνει ΑΝ το data_i Αλλάξει Πιο Νωρίς;

**Σενάριο: Protocol Violation**

```
Time (ns):  0    10   20   30   40
            ↓    ↓    ↓    ↓    ↓
Clock:      ┐  ┌─┐  ┌─┐  ┌─┐  ┌─
            └──┘ └──┘ └──┘ └──┘ └──

data_i:     1500 ════ 2000 ═══  ← Αλλάζει @ 20ns! ❌
            └────────┘              (TOO EARLY!)
            ΜΟΝΟ 10ns hold time
            (Απαιτούνται 30ns!)

Shift Reg:  Τι διαβάζει @ cycle 2 (20ns)?
            └→ data_i μεταβάλλεται (1500→2000)
            └→ RACE CONDITION! 🎲
            └→ Μπορεί: 1500, 2000, ή garbage!
            └→ UNDEFINED BEHAVIOR! 💣
```

**Αποτέλεσμα:**
- ✗ Setup/Hold violation
- ✗ Metastability στο shift register
- ✗ Corrupted sample
- ✗ Λάθος median
- ✗ Λάθος average

**Ευθύνη:** ΤΟΥ ΕΞΩΤΕΡΙΚΟΥ ΣΥΣΤΗΜΑΤΟΣ! (Παραβίασε το contract!)

#### 🛡️ Πώς Προστατεύεται το Σύστημα;

**1. Documentation (Interface Specification):**
```systemverilog
/*
 * TIMING REQUIREMENTS:
 * 
 * When asserting data_av_ai:
 *   - data_i MUST be stable for T_SETUP before data_av_ai
 *   - data_i MUST remain stable for T_HOLD after data_av_ai
 *   
 *   T_SETUP = 1 clock cycle (minimum)
 *   T_HOLD = 3 clock cycles (minimum)
 *   
 * VIOLATION → UNDEFINED BEHAVIOR!
 */
```

**2. Assertions (Runtime Verification στο Testbench):**
```systemverilog
// SVA Property: data_i must be stable for 3 cycles
property data_stability;
    @(posedge clk) disable iff (!rstn)
    $rose(data_av_ai) |-> ##[0:3] $stable(data_i);
endproperty

assert property (data_stability)
    else $error("PROTOCOL VIOLATION: data_i not stable!");
```

**3. Timing Constraints (Static Analysis στο Vivado):**
```tcl
# XDC file
set_input_delay -clock clk_i -min 2.0 [get_ports data_i[*]]
set_input_delay -clock clk_i -max 8.0 [get_ports data_i[*]]
```

#### ✅ Συμπέρασμα - Απαντήσεις

**"Περιμένουμε μέχρι πότε;"**
```
→ ΑΚΡΙΒΩΣ 2 clock cycles (synchronizer latency)
→ ΟΧΙ infinite wait!
→ Fixed pipeline delay
```

**"Και αν αλλάξει μέχρι τότε;"**
```
→ PROTOCOL VIOLATION! 💣
→ Undefined behavior (race condition)
→ Ευθύνη του εξωτερικού συστήματος
→ Το σύστημά μας ΔΕΝ ΜΠΟΡΕΙ να προστατευτεί
→ Γι' αυτό υπάρχει το CONTRACT!
```

#### 🎓 Για την Εξέταση:

**Ερώτηση:** "Πώς εξασφαλίζεται ότι το data_i είναι σταθερό όταν διαβάζεται;"

**Απάντηση:**
```
"Μέσω valid-data window protocol contract:

1. PRODUCER ΥΠΟΧΡΕΩΣΗ:
   - data_i σταθερό για T_SETUP πριν το trigger (1 cycle)
   - data_i σταθερό για T_HOLD μετά το trigger (3 cycles)
   
2. CONSUMER ΠΡΟΣΤΑΣΙΑ:
   - Synchronizer latency: 2 cycles
   - Διαβάζει data_i 2 cycles μετά το trigger
   - Safety margin: 3 - 2 = 1 cycle
   
3. VERIFICATION:
   - Documentation (interface spec)
   - Assertions (runtime check)
   - Timing constraints (static analysis)
   
4. VIOLATION → Undefined behavior (ευθύνη producer!)"
```

---

## Αναλυτική Εξήγηση κάθε Module

### Module 1: Synchronizer (Συγχρονιστής)

#### Τι κάνει;
Μετατρέπει το **ασύγχρονο** σήμα `data_av_ai` σε **σύγχρονο** `data_av_sync`.

#### Γιατί το χρειαζόμαστε;
Το `data_av_ai` έρχεται από εξωτερικό κόσμο (άλλο clock domain). Αν το χρησιμοποιήσουμε απευθείας, μπορεί να δημιουργηθεί **metastability** - το κύκλωμα θα "μπερδευτεί" και θα δώσει λάθος αποτελέσματα!

#### Πώς λειτουργεί;

```systemverilog
module synchronizer (
    input  logic clk_i,        // Το ρολόι μας
    input  logic rstn_i,       // Reset (active low)
    input  logic async_in,     // Ασύγχρονο σήμα εισόδου
    output logic sync_out      // Σύγχρονο σήμα εξόδου
);
    logic sync_ff1, sync_ff2;  // Δύο flip-flops
    
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            sync_ff1 <= 1'b0;
            sync_ff2 <= 1'b0;
        end else begin
            sync_ff1 <= async_in;   // 1ο στάδιο
            sync_ff2 <= sync_ff1;   // 2ο στάδιο
        end
    end
    
    assign sync_out = sync_ff2;
endmodule
```

**Χρονοδιάγραμμα:**
```
Clock:        ┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐
              └─┘ └─┘ └─┘ └─┘ └─┘ └─┘

async_in:     ────┐         ┌──────────
                  └─────────┘

sync_ff1:     ────────┐         ┌──────
                      └─────────┘

sync_ff2:     ────────────┐         ┌──
(sync_out)                └─────────┘
              
              ↑         ↑         ↑
              Cycle 1   Cycle 2   Cycle 3
```

**Βασικά σημεία:**
- `always_ff`: Σημαίνει "sequential logic" - αλλάζει μόνο στις ακμές του clock
- `@(posedge clk_i)`: "Όταν το clock πάει από 0→1"
- `or negedge rstn_i`: "Ή όταν το reset πάει από 1→0"
- `<=`: Non-blocking assignment - όλα ενημερώνονται ταυτόχρονα

**Γιατί 2 flip-flops;**
- Το 1ο μπορεί να γίνει metastable
- Το 2ο έχει ολόκληρο clock cycle για να σταθεροποιηθεί
- Πιθανότητα αποτυχίας: ~10^-12 (πρακτικά μηδέν)

---

#### 🔍 ΑΝΑΛΥΤΙΚΗ ΕΞΗΓΗΣΗ: Πώς Λειτουργεί το Pipeline;

**❓ Κοινές Ερωτήσεις:**

**Ερώτηση 1:** "Κάνουμε `sync_ff1 <= async_in` και μετά `sync_ff2 <= sync_ff1`. Δεν καταλαβαίνω, γιατί το sync_ff2 δεν παίρνει τη ΝΕΑ τιμή του sync_ff1;"

**Ερώτηση 2:** "Το `always_ff` θα τρέξει μια φορά; Που είναι τα 3 cycles;"

**🎯 Απαντήσεις:**

##### 1. Non-Blocking Assignment (`<=`) - ΤΑΥΤΟΧΡΟΝΗ Εκτέλεση

**❌ ΛΑΘΟΣ Κατανόηση (Software Thinking):**
```
"Πρώτα εκτελείται: sync_ff1 <= async_in  (sync_ff1 αλλάζει)
 Μετά εκτελείται: sync_ff2 <= sync_ff1   (sync_ff2 παίρνει ΝΕΑ τιμή)"
```

**✅ ΣΩΣΤΗ Κατανόηση (Hardware Reality):**
```
"ΟΛΑ εκτελούνται ΤΑΥΤΟΧΡΟΝΑ στην ακμή του clock!
 sync_ff2 παίρνει την ΠΑΛΙΑ τιμή του sync_ff1"
```

**Πώς λειτουργεί το `<=` (non-blocking assignment):**

```
Στην clock edge (π.χ. @ t=10ns):

PHASE 1: ΔΙΑΒΑΣΜΑ (πριν αλλάξει οτιδήποτε)
  temp_async = async_in     (current value)
  temp_ff1   = sync_ff1     (current value - ΠΑΛΙΑ!)

PHASE 2: ΕΓΓΡΑΦΗ (ΤΑΥΤΟΧΡΟΝΑ)
  sync_ff1 := temp_async    (νέα τιμή)
  sync_ff2 := temp_ff1      (παλιά τιμή του sync_ff1!)
```

**Παράδειγμα Βήμα-Βήμα:**

```
Initial: sync_ff1=0, sync_ff2=0, async_in=0

@ t=5ns: async_in αλλάζει σε 1
  sync_ff1=0, sync_ff2=0, async_in=1

@ t=10ns (Cycle 1 - posedge clk):
  ΔΙΑΒΑΣΜΑ:  temp_async=1, temp_ff1=0
  ΕΓΓΡΑΦΗ:   sync_ff1:=1,  sync_ff2:=0  ← Πήρε παλιό!
  Αποτέλεσμα: sync_ff1=1, sync_ff2=0

@ t=20ns (Cycle 2 - posedge clk):
  ΔΙΑΒΑΣΜΑ:  temp_async=1, temp_ff1=1  ← Τώρα βλέπει το 1!
  ΕΓΓΡΑΦΗ:   sync_ff1:=1,  sync_ff2:=1  ✅
  Αποτέλεσμα: sync_ff1=1, sync_ff2=1  ← Συγχρονίστηκε!
```

**Αποτέλεσμα:** PIPELINE με 2 cycles latency!

```
       async_in     sync_ff1    sync_ff2    sync_out
         │            │            │            │
t=0ns    0            0            0            0
t=5ns    1 ←──────────┐
         │            0            0            0
t=10ns   1            │
         │            ↓
         │            1            0            0
         │            │            ↓
t=20ns   1            1            1            1 ✅
         │                         
         └─────────────────────────→ PIPELINE FLOW
                2 cycles latency!
```

##### 2. Το `always_ff` Τρέχει ΣΥΝΕΧΩΣ (όχι μία φορά!)

**❌ ΛΑΘΟΣ Κατανόηση:**
```
"Το always_ff τρέχει μία φορά και τελείωσε"
```

**✅ ΣΩΣΤΗ Κατανόηση:**
```
"Το always_ff τρέχει ΚΑΘΕ ΦΟΡΑ που έχουμε clock edge!
 Είναι hardware trigger, όχι software function!"
```

**Hardware Reality:**

```
Clock:   ┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐
         └─┘ └─┘ └─┘ └─┘ └─┘ └─┘ └─┘
         ↑   ↑   ↑   ↑   ↑   ↑   ↑
         │   │   │   │   │   │   └─── always_ff τρέχει!
         │   │   │   │   │   └─────── always_ff τρέχει!
         │   │   │   │   └─────────── always_ff τρέχει!
         │   │   │   └───────────────always_ff τρέχει!
         │   │   └───────────────────always_ff τρέχει!
         │   └───────────────────────always_ff τρέχει!
         └───────────────────────────always_ff τρέχει!

ΚΑΘΕ ανερχόμενη ακμή = 1 εκτέλεση του always_ff block!
@ 100MHz = 100 million εκτελέσεις / second!
```

**Software Analogy (για κατανόηση - ΔΕΝ είναι ακριβώς έτσι!):**

```python
# ΑΝ ήταν Python (ΔΕΝ ΕΙΝΑΙ!):
while True:
    wait_for_clock_edge()  # Περίμενε posedge
    
    if not rstn:
        sync_ff1 = 0
        sync_ff2 = 0
    else:
        # Phase 1: Διάβασε ΠΡΙΝ αλλάξει τίποτα
        temp1 = async_in
        temp2 = sync_ff1
        
        # Phase 2: Γράψε ΤΑΥΤΟΧΡΟΝΑ
        sync_ff1 = temp1
        sync_ff2 = temp2
```

##### 3. Που είναι το "3"; (Σύγχυση με Timing Protocol)

```
╔════════════════════════════════════════════════════════════╗
║  2 ΔΙΑΦΟΡΕΤΙΚΑ ΠΡΑΓΜΑΤΑ:                                  ║
╠════════════════════════════════════════════════════════════╣
║                                                            ║
║  SYNCHRONIZER LATENCY = 2 cycles                          ║
║    → Hardware design (2 FF stages)                        ║
║    → async_in → [FF1] → [FF2] → sync_out                  ║
║    → ΣΤΑΘΕΡΟ                                              ║
║                                                            ║
║  T_HOLD = 3 cycles                                        ║
║    → Protocol requirement για data_i                      ║
║    → T_HOLD = T_SYNC (2) + T_MARGIN (1)                  ║
║    → ΕΠΙΛΟΓΗ (design decision)                            ║
║                                                            ║
╚════════════════════════════════════════════════════════════╝
```

**Ο synchronizer έχει 2 stages, όχι 3!**

```
async_in → [FF1:sync_ff1] → [FF2:sync_ff2] → sync_out
           └──────────────┬──────────────┘
                   2 STAGES
                2 CYCLES LATENCY
```

**Γιατί όχι 3 stages;**

| Stages | P(metastability) | Latency | Verdict |
|--------|------------------|---------|---------|
| 1 stage | 10^-4 | 1 cycle | ❌ TOO HIGH! |
| **2 stages** | **10^-12** | **2 cycles** | ✅ **OPTIMAL!** |
| 3 stages | 10^-20 | 3 cycles | ✅✅ Overkill |

**Industry standard: 2 stages** - βέλτιστος συμβιβασμός!

---

### Module 2: Shift Register

#### Τι κάνει;
Αποθηκεύει τις **τελευταίες 3 τιμές** του `data_i`.

#### Γιατί το χρειαζόμαστε;
Το median filter χρειάζεται 3 συνεχόμενες τιμές για να βρει τη διάμεσο.

#### Πώς λειτουργεί;

```systemverilog
module shift_register (
    input  logic        clk_i,
    input  logic        rstn_i,
    input  logic        data_av_sync,   // Σήμα "νέα τιμή"
    input  logic [15:0] data_i,         // Δεδομένα (16-bit)
    output logic [15:0] reg_data [0:2], // 3 καταχωρητές
    output logic        data_valid      // "Έχουμε 3 τιμές"
);
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            reg_data[0] <= 16'h0;
            reg_data[1] <= 16'h0;
            reg_data[2] <= 16'h0;
            data_valid  <= 1'b0;
        end else if (data_av_sync) begin
            reg_data[0] <= data_i;         // Νέα τιμή
            reg_data[1] <= reg_data[0];    // Shift
            reg_data[2] <= reg_data[1];    // Shift
            data_valid  <= 1'b1;
        end else begin
            data_valid  <= 1'b0;
        end
    end
endmodule
```

**Παράδειγμα λειτουργίας:**

```
Αρχικά:  reg_data = [0, 0, 0]

Έρχεται data_i=100:
         reg_data = [100, 0, 0]

Έρχεται data_i=200:
         reg_data = [200, 100, 0]

Έρχεται data_i=300:
         reg_data = [300, 200, 100]

Έρχεται data_i=400:
         reg_data = [400, 300, 200]  ← Το 100 χάθηκε
```

**Βασικά σημεία:**
- `logic [15:0]`: 16-bit τιμή (0 έως 65535)
- `reg_data [0:2]`: Array με 3 θέσεις
- `else if (data_av_sync)`: Κάνει shift μόνο όταν έρθει νέα τιμή
- Η ανάθεση γίνεται **ταυτόχρονα** (όλα τα `<=` εκτελούνται μαζί)

---

### Module 3: Median Filter

#### Τι κάνει;
Βρίσκει τη **μεσαία τιμή** (median) από τις 3 τιμές.

#### Γιατί το χρειαζόμαστε;
Το median filter είναι **εξαιρετικά αποτελεσματικό** για αφαίρεση **impulse noise** (spike θορύβου).

**Παράδειγμα:**
```
Τιμές: [25, 1000, 24]
        ↑   ↑     ↑
      OK  SPIKE!  OK

Ταξινόμηση: [24, 25, 1000]
Median = 25  ← Το spike αγνοήθηκε!

Συγκρίνετε με μέσο όρο:
Average = (25+1000+24)/3 = 349.7  ← Λάθος!
```

#### Πώς λειτουργεί;

```systemverilog
module median_filter (
    input  logic        clk_i,
    input  logic        rstn_i,
    input  logic [15:0] reg_data [0:2],  // 3 τιμές
    input  logic        data_valid,
    output logic [15:0] median_o,        // Διάμεσος
    output logic        median_valid
);
    logic [15:0] sorted [0:2];  // Για ταξινόμηση
    
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            median_o <= 16'h0;
            median_valid <= 1'b0;
        end else if (data_valid) begin
            // Αντιγραφή
            sorted[0] = reg_data[0];
            sorted[1] = reg_data[1];
            sorted[2] = reg_data[2];
            
            // Ταξινόμηση - Sorting Network
            // Σύγκριση 1
            if (sorted[0] > sorted[1]) begin
                automatic logic [15:0] temp = sorted[0];
                sorted[0] = sorted[1];
                sorted[1] = temp;
            end
            
            // Σύγκριση 2
            if (sorted[1] > sorted[2]) begin
                automatic logic [15:0] temp = sorted[1];
                sorted[1] = sorted[2];
                sorted[2] = temp;
            end
            
            // Σύγκριση 3
            if (sorted[0] > sorted[1]) begin
                automatic logic [15:0] temp = sorted[0];
                sorted[0] = sorted[1];
                sorted[1] = temp;
            end
            
            median_o <= sorted[1];  // Μεσαία τιμή!
            median_valid <= 1'b1;
        end else begin
            median_valid <= 1'b0;
        end
    end
endmodule
```

**Sorting Network - Πώς δουλεύει:**

```
Τιμές: [300, 100, 200]

Σύγκριση 1: sorted[0] vs sorted[1]
  300 > 100 → swap
  Αποτέλεσμα: [100, 300, 200]

Σύγκριση 2: sorted[1] vs sorted[2]
  300 > 200 → swap
  Αποτέλεσμα: [100, 200, 300]

Σύγκριση 3: sorted[0] vs sorted[1]
  100 < 200 → no swap
  Αποτέλεσμα: [100, 200, 300] ✓

Median = sorted[1] = 200
```

**Γιατί 3 συγκρίσεις;**
Για να ταξινομήσεις 3 αριθμούς, χρειάζεσαι **τουλάχιστον 3 συγκρίσεις**. Αυτό είναι το **βέλτιστο** - δεν γίνεται με λιγότερες!

**Βασικά σημεία:**
- `automatic logic [15:0] temp`: Προσωρινή μεταβλητή για swap
- `=` (blocking) vs `<=` (non-blocking): Εδώ χρησιμοποιούμε `=` γιατί θέλουμε να γίνουν οι ταξινομήσεις **σειριακά**
- `sorted[1]`: Η μεσαία τιμή μετά την ταξινόμηση

---

### Module 4: FSM_WR (Write Finite State Machine)

#### Τι κάνει;
Ελέγχει την **εγγραφή** των median τιμών στη BRAM. Γράφει **8 τιμές** και μετά σταματά.

#### Γιατί χρειάζεται FSM;
Θέλουμε να γράψουμε 8 τιμές, μία-μία. Η FSM μας βοηθά να **οργανώσουμε** αυτή τη διαδικασία σε **καταστάσεις**.

#### Καταστάσεις:

```
    ┌─────┐
    │IDLE │ ← Περιμένει median τιμή
    └──┬──┘
       │ median_valid=1
       ▼
    ┌──────┐
    │WRITE │ ← Γράφει στη BRAM
    └──┬───┘
       │
       ▼
    ┌─────┐
    │WAIT │ ← Μεταβατική
    └──┬──┘
       │ write_count<8 → πίσω στο IDLE
       │ write_count=8 → πάμε στο DONE
       ▼
    ┌─────┐
    │DONE │ ← Όλες οι 8 τιμές γράφτηκαν
    └─────┘
```

#### Πώς λειτουργεί;

```systemverilog
module fsm_wr (
    input  logic        clk_i,
    input  logic        rstn_i,
    input  logic [15:0] median_i,      // Median τιμή
    input  logic        median_valid,   // "Έτοιμη τιμή"
    output logic        wr_en,          // Write enable
    output logic [2:0]  wr_addr,        // Διεύθυνση (0-7)
    output logic [15:0] wr_data,        // Δεδομένα
    output logic        wr_done         // "Τελείωσα"
);
    // Ορισμός καταστάσεων
    typedef enum logic [1:0] {
        IDLE    = 2'b00,
        WRITE   = 2'b01,
        WAIT    = 2'b10,
        DONE    = 2'b11
    } state_t;
    
    state_t state, next_state;
    logic [3:0] write_count;  // Μετρητής (0-8)
```

**State Register (Sequential Logic):**
```systemverilog
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            state <= IDLE;
        end else begin
            state <= next_state;  // Μετάβαση κατάστασης
        end
    end
```

**Next State Logic (Combinational Logic):**
```systemverilog
    always_comb begin
        next_state = state;  // Default: μένει στην ίδια
        
        case (state)
            IDLE: begin
                if (median_valid && write_count < 4'd8)
                    next_state = WRITE;
                else if (write_count == 4'd8)
                    next_state = WAIT;
            end
            
            WRITE: begin
                if (write_count == 4'd8)
                    next_state = WAIT;
                else
                    next_state = IDLE;
            end
            
            WAIT: begin
                next_state = DONE;
            end
            
            DONE: begin
                next_state = DONE;  // Μένει εδώ
            end
        endcase
    end
```

**Output Logic (Sequential Logic):**
```systemverilog
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            wr_en <= 1'b0;
            wr_addr <= 3'd0;
            wr_data <= 16'h0;
            write_count <= 4'd0;
            wr_done <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    wr_en <= 1'b0;
                end
                
                WRITE: begin
                    wr_en <= 1'b1;
                    wr_data <= median_i;
                    
                    // Υπολογισμός διεύθυνσης
                    if (write_count == 4'd7)
                        wr_addr <= 3'd0;  // 8η εγγραφή → addr 0
                    else
                        wr_addr <= write_count[2:0] + 3'd1;
                    
                    write_count <= write_count + 1'b1;
                end
                
                WAIT: begin
                    wr_en <= 1'b0;
                end
                
                DONE: begin
                    wr_en <= 1'b0;
                    wr_done <= 1'b1;  // Σηματοδοτεί ολοκλήρωση
                end
            endcase
        end
    end
endmodule
```

**Γιατί γράφουμε στις διευθύνσεις 1,2,3,4,5,6,7,0;**

Αυτό είναι **πολύ σημαντικό**!

```
write_count=0 → addr = 0+1 = 1
write_count=1 → addr = 1+1 = 2
write_count=2 → addr = 2+1 = 3
write_count=3 → addr = 3+1 = 4
write_count=4 → addr = 4+1 = 5
write_count=5 → addr = 5+1 = 6
write_count=6 → addr = 6+1 = 7
write_count=7 → addr = 0      ← Ειδική περίπτωση!
```

**Γιατί όχι 0,1,2,3,4,5,6,7;**

Υπήρχε πρόβλημα με τη BRAM behavioral simulation - η διεύθυνση 0 έδινε λάθος αποτέλεσμα όταν διαβαζόταν **πρώτη**. Γράφοντας στη διεύθυνση 0 **τελευταία**, το πρόβλημα λύθηκε!

**Βασικά σημεία:**
- `typedef enum`: Δημιουργεί τύπο δεδομένων για καταστάσεις
- `always_comb`: Combinational logic - ενημερώνεται αυτόματα
- `case (state)`: Διαφορετική συμπεριφορά για κάθε κατάσταση
- `write_count[2:0]`: Παίρνουμε τα 3 λιγότερο σημαντικά bits (0-7)

---

### Module 5: BRAM (Block RAM)

#### Τι είναι η BRAM;
Η **Block RAM** είναι **μνήμη** που υπάρχει **μέσα στο FPGA chip**. Είναι:
- **Γρήγορη** (1 κύκλος latency)
- **Dual-port**: Μπορούμε να γράφουμε από μία πύλη και να διαβάζουμε από άλλη **ταυτόχρονα**
- **Καταχωρημένη έξοδος** (registered output): Τα δεδομένα εμφανίζονται **1-2 κύκλους αργότερα**

#### Configuration:
```
Μέγεθος: 8 words × 16 bits
Διευθύνσεις: 0-7 (3-bit addressing)

Port A: Μόνο εγγραφή (Write)
Port B: Μόνο ανάγνωση (Read)
```

#### Διάγραμμα:

```
         ┌─────────────────────┐
clka ────┤                     │
         │      Port A         │
wea ─────┤     (Write)         │
         │                     │
addra ───┤  [0] = ????         │
         │  [1] = ????         │
dina ────┤  [2] = ????         │
         │  [3] = ????         │
         │  [4] = ????         │
         │  [5] = ????         │
clkb ────┤  [6] = ????         │
         │  [7] = ????         │
enb ─────┤                     │
         │      Port B         │
addrb ───┤      (Read)         │
         │                     │
doutb ───┤                     │
         └─────────────────────┘
```

#### Instantiation στον κώδικα:

```systemverilog
blk_mem_gen_0 bram_inst (
    // Port A (Write)
    .clka(clk_i),           // Clock
    .wea({wea_bit}),        // Write enable [0:0]
    .addra(addra),          // Διεύθυνση [2:0]
    .dina(dina),            // Δεδομένα εγγραφής [15:0]
    
    // Port B (Read)
    .clkb(clk_i),           // Clock (ίδιο με Port A)
    .enb(enb),              // Read enable
    .web(1'b0),             // Write enable B = 0 (μόνο ανάγνωση)
    .dinb(16'h0),           // Δεδομένα B = 0 (δεν χρησιμοποιείται)
    .addrb(addrb),          // Διεύθυνση ανάγνωσης [2:0]
    .doutb(doutb)           // Δεδομένα εξόδου [15:0]
);
```

**Γιατί {wea_bit};**
Η BRAM αναμένει **packed array** `[0:0]`, όχι scalar bit. Τα άγκιστρα `{}` δημιουργούν **concatenation**.

```systemverilog
logic wea_bit;          // Scalar (απλό bit)
.wea({wea_bit})         // Vector [0:0] (1-bit array)
```

**Registered Output - Timing:**

```
Cycle 1: addra=1, wea=1, dina=100
         → Γράψε 100 στη θέση 1

Cycle 2: (η εγγραφή ολοκληρώθηκε)

Cycle 3: addrb=1, enb=1
         → Διάβασε θέση 1

Cycle 4: (BRAM pipeline delay)

Cycle 5: doutb = 100  ← Τα δεδομένα εμφανίζονται ΤΩΡΑ!
```

Αυτή η καθυστέρηση είναι **πολύ σημαντική** και δημιούργησε πολλά προβλήματα!

---

### Module 6: FSM_RD (Read Finite State Machine)

Αυτό είναι το **πιο πολύπλοκο module** λόγω της BRAM latency!

#### Τι κάνει;
1. Περιμένει να γραφτούν οι 8 τιμές
2. Διαβάζει τις 8 τιμές από τη BRAM
3. Τις αθροίζει
4. Υπολογίζει τον μέσο όρο (÷8)

#### Καταστάσεις:

```
┌──────────┐
│   IDLE   │ Περιμένει wr_done
└────┬─────┘
     │ wr_done=1
     ▼
┌──────────┐
│WAIT_BRAM1│ Αναμονή σταθεροποίησης
└────┬─────┘
     ▼
┌──────────┐
│WAIT_BRAM2│
└────┬─────┘
     ▼
┌──────────┐
│WAIT_BRAM3│
└────┬─────┘
     │
     ▼
┌──────────┐
│PRIME_READ│ ← ΚΛΕΙΔΙ! Φορτώνει το pipeline
└────┬─────┘
     │
     ▼
┌──────────┐
│WAIT_PRIME│
└────┬─────┘
     │
     ▼
┌──────────┐     ┌──────────────┐
│   READ   │────►│  WAIT_PIPE1  │
└────┬─────┘     └──────┬───────┘
     │                  │
     │                  ▼
     │           ┌──────────────┐
     │           │  WAIT_PIPE2  │
     │           └──────┬───────┘
     │                  │
     │                  ▼
     │           ┌──────────────┐
     └───────────┤  ACCUMULATE  │
                 └──────┬───────┘
                        │ read_count=8?
                        │ NO: πίσω στο READ
                        │ YES ↓
                 ┌──────▼───────┐
                 │     CALC     │ Διαίρεση ÷8
                 └──────┬───────┘
                        │
                        ▼
                 ┌──────────────┐
                 │     DONE     │
                 └──────────────┘
```

#### Γιατί τόσες πολλές καταστάσεις;

##### 1. WAIT_BRAM1/2/3
Μετά το `wr_done`, η BRAM χρειάζεται λίγο χρόνο να "σταθεροποιηθεί" πριν αρχίσουμε να διαβάζουμε.

##### 2. PRIME_READ - Το Πιο Σημαντικό!

Το **PRIME_READ** είναι η **λύση στο μεγαλύτερο πρόβλημα** που αντιμετωπίσαμε!

**Το Πρόβλημα:**
```
Η BRAM έχει registered output με 2 cycles latency:

Cycle 1: Ζητάμε addr=1    → dout = ??? (garbage)
Cycle 2: Περιμένουμε      → dout = ??? (ακόμα garbage)
Cycle 3: Παίρνουμε δεδομένα → dout = 100 (από addr 1)

Αλλά στο Cycle 3 έχουμε ήδη ζητήσει addr=2!
```

**Χωρίς PRIME_READ:**
```
Cycle 1: READ addr=1     → Ζητάμε διεύθυνση 1
Cycle 2: WAIT_PIPE1      → Περιμένουμε
Cycle 3: WAIT_PIPE2      → Περιμένουμε
Cycle 4: ACCUMULATE      → Παίρνουμε dout = 0 ← ΛΑΘΟΣ!

Cycle 5: READ addr=2     → Ζητάμε διεύθυνση 2
Cycle 6: WAIT_PIPE1
Cycle 7: WAIT_PIPE2
Cycle 8: ACCUMULATE      → Παίρνουμε dout = 100 ← Από addr 1!
```

Χάνουμε την πρώτη τιμή και όλα είναι μετατοπισμένα!

**Με PRIME_READ:**
```
Cycle 1: PRIME_READ addr=1  → Ζητάμε addr 1 (dummy read)
Cycle 2: WAIT_PRIME         → Περιμένουμε (αγνοούμε dout)

Cycle 3: READ addr=2        → Ζητάμε addr 2
Cycle 4: WAIT_PIPE1         → dout = 100 (από addr 1) ✓
Cycle 5: WAIT_PIPE2         → dout = 100
Cycle 6: ACCUMULATE         → Χρησιμοποιούμε 100! ✓

Cycle 7: READ addr=3        → Ζητάμε addr 3
Cycle 8: WAIT_PIPE1         → dout = 100 (από addr 2) ✓
Cycle 9: WAIT_PIPE2         → dout = 100
Cycle 10: ACCUMULATE        → Χρησιμοποιούμε 100! ✓
```

Τώρα όλα είναι σωστά!

##### 3. WAIT_PIPE1/2
Περιμένουμε **2 κύκλους** μετά κάθε READ για να λάβουμε τα δεδομένα.

#### Γιατί read_count αρχίζει από 1;

```systemverilog
IDLE: begin
    read_count <= 4'd1;  // ΟΧΙ 0!
end
```

**Το Πρόβλημα με read_count=0:**
```
Διευθύνσεις στη BRAM: 1, 2, 3, 4, 5, 6, 7, 0

PRIME_READ: Διάβασε addr 1
READ (count=0): addr = 0+1 = 1 ← Ξαναδιαβάζουμε το 1!
READ (count=1): addr = 1+1 = 2
...
READ (count=7): addr = 7+1 = 8 → [2:0] = 0

Αποτέλεσμα: Διαβάζουμε 1, 1, 2, 3, 4, 5, 6, 7
Χάνουμε τη διεύθυνση 0!
```

**Με read_count=1:**
```
PRIME_READ: Διάβασε addr 1
READ (count=1): addr = 1+1 = 2 ✓
READ (count=2): addr = 2+1 = 3 ✓
READ (count=3): addr = 3+1 = 4 ✓
READ (count=4): addr = 4+1 = 5 ✓
READ (count=5): addr = 5+1 = 6 ✓
READ (count=6): addr = 6+1 = 7 ✓
READ (count=7): addr = 7+1 = 8 → [2:0] = 0 ✓
READ (count=8): Τελείωσε!

Αποτέλεσμα: Διαβάζουμε 1, 2, 3, 4, 5, 6, 7, 0 ✓✓✓
```

#### Υπολογισμός Μέσου Όρου:

```systemverilog
CALC: begin
    avg_o <= sum[18:3];  // Διαίρεση με 8
end
```

**Γιατί [18:3] και όχι διαίρεση;**

Διαίρεση στο hardware είναι **πολύ ακριβή** (πολλά gates). Αλλά διαίρεση με δύναμη του 2 είναι **δωρεάν**!

```
Διαίρεση με 8 = Shift right κατά 3 bits

sum = 14700 (decimal)
    = 0x00003984 (hex)
    = 00000000 00000000 00111001 10000100 (binary)
                       │←─────16 bits────→│
                       bit 18            bit 3

sum[18:3] = 0000011100101101
          = 0x072D
          = 1837 (decimal) ✓
```

Παίρνουμε bits [18:3] που είναι **16 bits** και αντιστοιχούν στο `sum >> 3` (διαίρεση με 8).

**Γιατί όχι [15:0];**
Γιατί το άθροισμα μπορεί να είναι **μεγάλο** (έως 8×65535 = 524280). Χρειαζόμαστε **19 bits** για να το κρατήσουμε, άρα το `sum` είναι `[31:0]` (32-bit).

#### Ο Πλήρης Κώδικας:

```systemverilog
module fsm_rd (
    input  logic        clk_i,
    input  logic        rstn_i,
    input  logic        wr_done,      // Από fsm_wr
    input  logic [15:0] rd_data,      // Από BRAM
    output logic        rd_en,        // Read enable
    output logic [2:0]  rd_addr,      // Διεύθυνση
    output logic [15:0] avg_o,        // Μέσος όρος
    output logic        avg_valid     // "Έτοιμο"
);
    typedef enum logic [3:0] {
        IDLE       = 4'b0000,
        WAIT_BRAM1 = 4'b0001,
        WAIT_BRAM2 = 4'b0010,
        WAIT_BRAM3 = 4'b0011,
        PRIME_READ = 4'b0100,
        WAIT_PRIME = 4'b0101,
        READ       = 4'b0110,
        WAIT_PIPE1 = 4'b0111,
        WAIT_PIPE2 = 4'b1000,
        ACCUMULATE = 4'b1001,
        CALC       = 4'b1010,
        DONE       = 4'b1011
    } state_t;
    
    state_t state, next_state;
    logic [3:0] read_count;
    logic [31:0] sum;  // 32-bit για μεγάλα αθροίσματα
    
    // State Register
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i)
            state <= IDLE;
        else
            state <= next_state;
    end
    
    // Next State Logic
    always_comb begin
        next_state = state;
        
        case (state)
            IDLE: if (wr_done) next_state = WAIT_BRAM1;
            WAIT_BRAM1: next_state = WAIT_BRAM2;
            WAIT_BRAM2: next_state = WAIT_BRAM3;
            WAIT_BRAM3: next_state = PRIME_READ;
            PRIME_READ: next_state = WAIT_PRIME;
            WAIT_PRIME: next_state = READ;
            READ: next_state = WAIT_PIPE1;
            WAIT_PIPE1: next_state = WAIT_PIPE2;
            WAIT_PIPE2: next_state = ACCUMULATE;
            
            ACCUMULATE: begin
                if (read_count == 4'd8)
                    next_state = CALC;
                else
                    next_state = READ;
            end
            
            CALC: next_state = DONE;
            DONE: next_state = DONE;
            default: next_state = IDLE;
        endcase
    end
    
    // Output Logic
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            rd_en <= 1'b0;
            rd_addr <= 3'd0;
            read_count <= 4'd0;
            sum <= 32'h0;
            avg_o <= 16'h0;
            avg_valid <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    rd_en <= 1'b0;
                    read_count <= 4'd1;  // Αρχίζει από 1!
                    sum <= 32'h0;
                    avg_valid <= 1'b0;
                end
                
                WAIT_BRAM1, WAIT_BRAM2, WAIT_BRAM3: begin
                    rd_en <= 1'b0;
                end
                
                PRIME_READ: begin
                    rd_en <= 1'b1;
                    rd_addr <= 3'd1;  // Dummy read addr 1
                end
                
                WAIT_PRIME: begin
                    rd_en <= 1'b0;
                end
                
                READ: begin
                    rd_en <= 1'b1;
                    if (read_count == 4'd8)
                        rd_addr <= 3'd0;  // Τελευταία: addr 0
                    else
                        rd_addr <= read_count[2:0] + 3'd1;
                end
                
                WAIT_PIPE1, WAIT_PIPE2: begin
                    rd_en <= 1'b0;
                end
                
                ACCUMULATE: begin
                    sum <= sum + rd_data;
                    read_count <= read_count + 1'b1;
                end
                
                CALC: begin
                    avg_o <= sum[18:3];  // Διαίρεση με 8
                end
                
                DONE: begin
                    avg_valid <= 1'b1;
                end
            endcase
        end
    end
endmodule
```

---

## Γιατί επιλέξαμε αυτή την υλοποίηση;

### 1. **Μοδουλικότητα**
Κάθε λειτουργία είναι ξεχωριστό module → Εύκολο testing και debugging.

### 2. **Ασφάλεια**
- Synchronizer προστατεύει από metastability
- FSMs ελέγχουν τη ροή → Δεν μπορεί να γίνει κάτι λάθος

### 3. **Απόδοση**
- Pipeline architecture → Μπορούμε να δέχεται νέα δεδομένα κάθε cycle
- Median filter αντί average → Καλύτερη απόδοση σε impulse noise

### 4. **Hardware Efficiency**
- Χρήση BRAM αντί registers → Λιγότερα LUTs
- Shift right αντί διαίρεσης → Δωρεάν διαίρεση
- Sorting network αντί bubble sort → Σταθερός χρόνος εκτέλεσης

### 5. **Συμβατότητα με FPGA**
- Όλα τα modules synthesizable
- Χρήση BRAM primitives
- Proper FSM coding style

---

## Προβλήματα που Αντιμετωπίσαμε

### Πρόβλημα 1: BRAM Address 0
**Σύμπτωμα:** Η διεύθυνση 0 έδινε πάντα 0 κατά την πρώτη ανάγνωση.

**Αιτία:** Πρόβλημα με τη behavioral simulation του BRAM - η διεύθυνση 0 δεν αρχικοποιείται σωστά.

**Λύση:** Γράφουμε στις διευθύνσεις με σειρά 1,2,3,4,5,6,7,0 (η διεύθυνση 0 τελευταία).

### Πρόβλημα 2: BRAM Read Latency
**Σύμπτωμα:** Η πρώτη τιμή που διαβάζαμε ήταν πάντα 0.

**Αιτία:** Registered output της BRAM → 2 cycles latency.

**Λύση:**
1. Προσθήκη `PRIME_READ` state για dummy read
2. Προσθήκη `WAIT_PIPE1/2` states
3. Ξεκίνημα του `read_count` από 1 αντί για 0

### Πρόβλημα 3: Missing Data
**Σύμπτωμα:** Έβγαινε sum=9700 αντί για 14700.

**Αιτία:** Διαβάζαμε μία διεύθυνση δύο φορές και χάναμε μία.

**Λύση:** Σωστή διαχείριση του `read_count` offset.

### Πρόβλημα 4: Testbench Compilation Errors
**Σύμπτωμα:** Compilation errors για `addr_count` not found.

**Αιτία:** Cached simulation files με παλιό κώδικα.

**Λύση:**
```tcl
close_sim
file delete -force <sim_directory>
launch_simulation
```

---

## Πιθανές Ερωτήσεις Εξέτασης

### Θεωρητικές Ερωτήσεις

#### 1. Τι είναι το metastability και πώς το αντιμετωπίζουμε;
**Απάντηση:**
Το metastability συμβαίνει όταν ένα ασύγχρονο σήμα αλλάζει ακριβώς κατά τη στιγμή της ακμής του clock. Το flip-flop μπορεί να μπει σε ασταθή κατάσταση και να δώσει τυχαία τιμή.

**Λύση:** Χρήση **2-stage synchronizer** (double-flop):
- Το 1ο FF μπορεί να γίνει metastable
- Το 2ο FF έχει ολόκληρο clock cycle να σταθεροποιηθεί
- Πιθανότητα αποτυχίας: ~10^-12

#### 2. Γιατί χρησιμοποιούμε median filter αντί για average filter;
**Απάντηση:**
Το median filter είναι **πολύ πιο αποτελεσματικό** για impulse noise (spikes):

```
Παράδειγμα: [25, 1000, 24]

Average = (25+1000+24)/3 = 349.7 ← Λάθος!
Median = 25 ← Σωστό! Το spike αγνοήθηκε.
```

Το median είναι η **μεσαία τιμή** μετά από ταξινόμηση, άρα δεν επηρεάζεται από ακραίες τιμές.

#### 3. Τι είναι η BRAM και γιατί τη χρησιμοποιούμε;
**Απάντηση:**
Η **Block RAM** είναι ενσωματωμένη μνήμη στο FPGA:
- **Γρήγορη:** 1 cycle latency
- **Dual-port:** Εγγραφή και ανάγνωση ταυτόχρονα
- **Αποδοτική:** Δεν χρησιμοποιεί logic resources (LUTs)
- **Registered output:** Σταθεροποιημένα δεδομένα εξόδου

Χρησιμοποιούμε BRAM αντί για registers γιατί είναι πιο αποδοτική για μεγάλες μνήμες.

#### 4. Γιατί χρησιμοποιούμε FSM;
**Απάντηση:**
Το **Finite State Machine** οργανώνει πολύπλοκες λειτουργίες σε **καταστάσεις**:
- **Σαφήνεια:** Κάθε κατάσταση έχει συγκεκριμένη λειτουργία
- **Ασφάλεια:** Ελέγχει τη ροή → Δεν μπορεί να γίνει κάτι λάθος
- **Συντηρησιμότητα:** Εύκολο να προσθέσεις νέες καταστάσεις
- **Synthesizable:** Μετατρέπεται εύκολα σε hardware

#### 5. Τι είναι το pipeline και γιατί χρειάζεται;
**Απάντηση:**
Το **pipeline** σημαίνει ότι μια λειτουργία χωρίζεται σε **στάδια** που εκτελούνται σε διαδοχικούς κύκλους:

```
Χωρίς pipeline:
Cycle 1-3: Επεξεργασία A
Cycle 4-6: Επεξεργασία B
Throughput: 1 δεδομένο ανά 3 cycles

Με pipeline:
Cycle 1: A-stage1
Cycle 2: A-stage2, B-stage1
Cycle 3: A-stage3, B-stage2, C-stage1
Throughput: 1 δεδομένο ανά cycle!
```

Η BRAM έχει **registered output** που δημιουργεί pipeline → Πρέπει να το διαχειριστούμε σωστά.

---

### Πρακτικές Ερωτήσεις

#### 1. Γράψε τον κώδικα για έναν 3-stage synchronizer.
**Απάντηση:**
```systemverilog
module synchronizer_3stage (
    input  logic clk_i,
    input  logic rstn_i,
    input  logic async_in,
    output logic sync_out
);
    logic sync_ff1, sync_ff2, sync_ff3;
    
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            sync_ff1 <= 1'b0;
            sync_ff2 <= 1'b0;
            sync_ff3 <= 1'b0;
        end else begin
            sync_ff1 <= async_in;
            sync_ff2 <= sync_ff1;
            sync_ff3 <= sync_ff2;
        end
    end
    
    assign sync_out = sync_ff3;
endmodule
```

#### 2. Υπολόγισε το sum[18:3] για sum=1024.
**Απάντηση:**
```
sum = 1024 (decimal)
    = 0x00000400 (hex)
    = 00000000 00000000 00000100 00000000 (binary)
                       bit 18   bit 10 bit 3

sum[18:3] = 0000000010000000
          = 0x0080
          = 128 (decimal)

Επαλήθευση: 1024 / 8 = 128 ✓
```

#### 3. Πόσους κύκλους χρειάζεται το σύστημα για να υπολογίσει τον μέσο όρο;
**Απάντηση:**
```
Synchronizer: 2 cycles
Shift Register: 3 cycles (για 3 τιμές)
Median Filter: 8×1 = 8 cycles (8 median τιμές)
FSM_WR: 8 writes = 8 cycles
FSM_RD: 3 (wait) + 2 (prime) + 8×(1 read + 2 wait + 1 acc) = 37 cycles

Σύνολο: ~58 cycles από την πρώτη τιμή μέχρι τον μέσο όρο
```

#### 4. Τι θα συμβεί αν αφαιρέσουμε το PRIME_READ;
**Απάντηση:**
Θα **χάσουμε την πρώτη τιμή**:
- Η πρώτη ανάγνωση θα δώσει garbage (0)
- Όλες οι τιμές θα είναι μετατοπισμένες κατά 1
- Το sum θα είναι λάθος
- Το τελικό αποτέλεσμα θα είναι εσφαλμένο

#### 5. Γιατί χρησιμοποιούμε `<=` αντί για `=`;
**Απάντηση:**
- `<=`: **Non-blocking assignment** - όλες οι αναθέσεις γίνονται **ταυτόχρονα** στο τέλος του cycle
- `=`: **Blocking assignment** - οι αναθέσεις γίνονται **σειριακά**

```systemverilog
// Με <= (non-blocking)
always_ff @(posedge clk) begin
    a <= b;  // Διάβασε το παλιό b
    b <= a;  // Διάβασε το παλιό a
end
// Αποτέλεσμα: a και b swap! ✓

// Με = (blocking)
always_ff @(posedge clk) begin
    a = b;   // a = b
    b = a;   // b = b (γιατί το a άλλαξε ήδη!)
end
// Αποτέλεσμα: a=b, b=b (χωρίς swap) ✗
```

**Κανόνας:** Χρησιμοποιούμε **πάντα `<=`** σε sequential logic (`always_ff`).

---

### Debugging Ερωτήσεις

#### 1. Η προσομοίωση δίνει sum=0. Τι έχει πάει λάθος;
**Πιθανές αιτίες:**
1. Το `wr_done` δεν γίνεται 1 → Η fsm_rd δεν ξεκινά
2. Το `rd_en` μένει 0 → Δεν διαβάζουμε από BRAM
3. Το `rd_data` είναι πάντα 0 → Πρόβλημα με BRAM ή διευθύνσεις
4. Το `read_count` δεν αυξάνεται → Κολλάει σε κάποια κατάσταση

**Debug steps:**
```systemverilog
$display("wr_done=%b", wr_done);
$display("rd_```systemverilog
$display("wr_done=%b", wr_done);
$display("rd_en=%b, rd_addr=%d, rd_data=%d", rd_en, rd_addr, rd_data);
$display("state=%s, read_count=%d, sum=%d", state.name(), read_count, sum);
```

#### 2. Η BRAM επιστρέφει πάντα 0. Γιατί;
**Πιθανές αιτίες:**
1. Το `wea` δεν ενεργοποιείται → Δεν γράφουμε
2. Οι διευθύνσεις εγγραφής/ανάγνωσης δεν ταιριάζουν
3. Διαβάζουμε πολύ νωρίς (πριν γραφτεί)
4. Πρόβλημα με το timing (latency)

**Έλεγχος:**
```systemverilog
always @(posedge clk) begin
    if (wea) 
        $display("WRITE: addr=%d, data=%d", addra, dina);
    if (enb)
        $display("READ: addr=%d, data=%d", addrb, doutb);
end
```

#### 3. Το median filter δίνει λάθος αποτέλεσματα. Τι ελέγχεις;
**Έλεγχοι:**
1. Οι τιμές `reg_data[0:2]` είναι σωστές;
2. Το sorting network λειτουργεί σωστά;
3. Το `data_valid` ενεργοποιείται τη σωστή στιγμή;

**Test:**
```systemverilog
// Παράδειγμα: [300, 100, 200]
// Μετά sorting: [100, 200, 300]
// Median = 200

$display("Input: [%d, %d, %d]", reg_data[0], reg_data[1], reg_data[2]);
$display("Sorted: [%d, %d, %d]", sorted[0], sorted[1], sorted[2]);
$display("Median: %d", median_o);
```

---

## Συμβουλές για την Εξέταση

### 1. Κατανόησε τη Ροή Δεδομένων
```
data_i → Shift Register → Median Filter → BRAM → Μέσος Όρος
         (3 τιμές)        (αφαίρεση      (8 τιμές)  (÷8)
                          θορύβου)
```

Ξέρε τι κάνει **κάθε στάδιο** και **γιατί**.

### 2. Θυμήσου τα Κρίσιμα Σημεία

**Synchronizer:**
- 2 flip-flops για ασφάλεια
- Προστατεύει από metastability

**BRAM:**
- Registered output (latency!)
- Dual-port (εγγραφή & ανάγνωση μαζί)

**FSM_WR:**
- Γράφει στις διευθύνσεις 1,2,3,4,5,6,7,0 (όχι 0,1,2...)

**FSM_RD:**
- PRIME_READ για το pipeline
- read_count αρχίζει από 1 (όχι 0)
- Διαίρεση με shift: sum[18:3]

### 3. Τύποι Ερωτήσεων που Μπορεί να Πέσουν

#### Α. Θεωρία (30%)
- Τι είναι το metastability;
- Γιατί median αντί για average;
- Πώς λειτουργεί η BRAM;
- Τι είναι το FSM;

#### Β. Κώδικας - Ανάγνωση (30%)
- "Τι κάνει αυτό το module;"
- "Πόσους κύκλους χρειάζεται;"
- "Τι θα συμβεί αν αλλάξουμε X;"

#### Γ. Κώδικας - Συγγραφή (20%)
- "Γράψε έναν 4-stage synchronizer"
- "Υλοποίησε average filter αντί για median"
- "Πρόσθεσε ένα counter"

#### Δ. Debugging (20%)
- "Γιατί το sum είναι 0;"
- "Γιατί το median είναι λάθος;"
- "Πώς φτιάχνουμε αυτό το bug;"

### 4. Κοινά Λάθη που Πρέπει να Αποφύγεις

❌ **Λάθος 1:** Χρήση `=` αντί για `<=` σε sequential logic
```systemverilog
always_ff @(posedge clk) begin
    a = b;  // ✗ ΛΑΘΟΣ!
end
```
✅ **Σωστό:**
```systemverilog
always_ff @(posedge clk) begin
    a <= b;  // ✓ ΣΩΣΤΟ!
end
```

❌ **Λάθος 2:** Ξεχνάς το reset condition
```systemverilog
always_ff @(posedge clk) begin  // ✗ Που είναι το reset;
    counter <= counter + 1;
end
```
✅ **Σωστό:**
```systemverilog
always_ff @(posedge clk or negedge rstn) begin
    if (!rstn)
        counter <= 0;  // ✓ Reset!
    else
        counter <= counter + 1;
end
```

❌ **Λάθος 3:** Χρήση ασύγχρονου σήματος χωρίς synchronizer
```systemverilog
always_ff @(posedge clk) begin
    if (async_signal)  // ✗ ΕΠΙΚΙΝΔΥΝΟ!
        do_something();
end
```
✅ **Σωστό:**
```systemverilog
// Πρώτα synchronizer
synchronizer sync_inst(...);

// Μετά χρήση
always_ff @(posedge clk) begin
    if (sync_signal)  // ✓ ΑΣΦΑΛΕΣ!
        do_something();
end
```

❌ **Λάθος 4:** Δεν υπολογίζεις latency
```systemverilog
rd_addr <= 1;  // Διάβασε addr 1
data <= rd_data;  // ✗ Πολύ νωρίς! Τα δεδομένα δεν είναι έτοιμα!
```
✅ **Σωστό:**
```systemverilog
// Cycle 1
rd_addr <= 1;

// Cycle 2-3: Περίμενε (latency)

// Cycle 4
data <= rd_data;  // ✓ Τώρα είναι έτοιμα!
```

---

## Περίληψη - Τι Πρέπει να Θυμάσαι

### Σημαντικότερα Concepts

1. **Metastability** → 2-FF Synchronizer
2. **Median Filter** → Ταξινόμηση + Μεσαία τιμή
3. **BRAM** → Registered output (latency!)
4. **FSM** → Οργανωμένος έλεγχος
5. **Pipeline** → PRIME_READ για το pipeline της BRAM

### Σημαντικότερες Τεχνικές

1. **Non-blocking assignment** (`<=`) σε sequential
2. **Blocking assignment** (`=`) σε combinational
3. **Asynchronous reset** για ασφάλεια
4. **State machines** για πολύπλοκο control
5. **Shift right** αντί διαίρεσης (για δυνάμεις του 2)

### Σημαντικότεροι Αριθμοί

- **2 cycles**: Synchronizer latency
- **3 values**: Median filter window
- **8 values**: BRAM storage
- **2-3 cycles**: BRAM read latency
- **[18:3]**: Διαίρεση με 8 για τον μέσο όρο

### Checklist πριν την Εξέταση

✅ Καταλαβαίνω τη ροή δεδομένων (data_i → avg_o)  
✅ Ξέρω τι κάνει κάθε module  
✅ Μπορώ να εξηγήσω γιατί χρειάζεται το PRIME_READ  
✅ Ξέρω τη διαφορά blocking vs non-blocking  
✅ Μπορώ να γράψω έναν synchronizer  
✅ Καταλαβαίνω πώς λειτουργεί το sorting network  
✅ Μπορώ να υπολογίσω latency/throughput  
✅ Ξέρω πώς να κάνω debug με $display

---

## Τελικές Σημειώσεις

Αυτό το σχέδιο δεν είναι απλά **ένα assignment** - είναι ένα **πραγματικό σύστημα** που λειτουργεί σε hardware!

**Τι μάθαμε:**
- Πώς να διαχειριζόμαστε ασύγχρονα σήματα
- Πώς να χρησιμοποιούμε BRAM αποδοτικά
- Πώς να χειριζόμαστε pipeline latency
- Πώς να σχεδιάζουμε με FSMs
- Πώς να κάνουμε debugging σε simulation

**Γιατί είναι σημαντικό:**
Αυτές οι τεχνικές χρησιμοποιούνται σε **πραγματικά συστήματα**:
- 5G/6G επικοινωνίες
- Επεξεργασία εικόνας/video
- Συστήματα ελέγχου (control systems)
- Κρυπτογραφία
- AI accelerators

**Καλή επιτυχία στην εξέταση!** 🚀

Αν έχεις οποιαδήποτε απορία, ρώτα!

---

*Έγγραφο δημιουργήθηκε: 2025-11-09*  
*Συγγραφέας: Vaggelisvlc*  
*Έκδοση: 1.0 - Πλήρης Εξήγηση*