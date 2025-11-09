`timescale 1ns/1ps

//═══════════════════════════════════════════════════════════════════════════
// SYNCHRONIZER - 2-Stage Flip-Flop Synchronizer
//═══════════════════════════════════════════════════════════════════════════
//
// ΛΕΙΤΟΥΡΓΙΑ:
//   Μετατρέπει ασύγχρονο σήμα (async_in) σε σύγχρονο (sync_out)
//   με χρήση 2 flip-flops σε σειρά (pipeline).
//
// LATENCY: 2 clock cycles
//
// ΧΡΟΝΟΔΙΑΓΡΑΜΜΑ:
//
//   Clock:     ┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐
//              └─┘ └─┘ └─┘ └─┘ └─┘
//   Cycle:     0   1   2   3   4
//
//   async_in:  0 ───┐         ┌──── (ασύγχρονο - αλλάζει οποτεδήποτε)
//                   └─────────┘
//
//   sync_reg1: 0 ───────┐         ┌── (1ο FF - captures @ cycle 1)
//                       └─────────┘
//
//   sync_reg2: 0 ───────────┐         ┌── (2ο FF - captures @ cycle 2)
//   (sync_out)              └─────────┘
//
// ΓΙΑΤΙ 2 STAGES;
//   - 1ο FF μπορεί να γίνει metastable (αν async_in αλλάζει στην ακμή)
//   - 2ο FF διαβάζει σταθεροποιημένη τιμή (1 cycle αργότερα)
//   - Πιθανότητα metastability: ~10^-12 (αποδεκτή!)
//
//═══════════════════════════════════════════════════════════════════════════

module synchronizer (
    input  logic clk_i,      // System clock
    input  logic rstn_i,     // Active-low async reset
    input  logic async_in,   // Asynchronous input signal
    output logic sync_out    // Synchronized output signal
);
    // Internal pipeline registers
    logic sync_reg1;  // 1st stage FF
    logic sync_reg2;  // 2nd stage FF

    // ═══════════════════════════════════════════════════════════════════
    // 2-STAGE SYNCHRONIZER PIPELINE
    // ═══════════════════════════════════════════════════════════════════
    //
    // ⚠️ ΚΡΙΣΙΜΟ: Αυτό το block τρέχει ΚΑΘΕ ΦΟΡΑ που έχουμε clock edge!
    //             ΔΕΝ τρέχει μία φορά - τρέχει συνεχώς!
    //
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            // RESET: Καθαρισμός pipeline
            sync_reg1 <= 1'b0;
            sync_reg2 <= 1'b0;
        end else begin
            // ΚΑΝΟΝΙΚΗ ΛΕΙΤΟΥΡΓΙΑ (τρέχει ΚΑΘΕ clock cycle):
            //
            // ⚠️ ΣΗΜΑΝΤΙΚΟ: Αυτά γίνονται ΤΑΥΤΟΧΡΟΝΑ, ΟΧΙ σειριακά!
            //
            // Τη στιγμή της clock edge:
            // 1. Διαβάζονται όλες οι δεξιές τιμές (async_in, sync_reg1)
            // 2. Υπολογίζονται οι νέες τιμές
            // 3. Ενημερώνονται ΤΑΥΤΟΧΡΟΝΑ όλα τα registers
            //
            // PIPELINE STAGE 1: FF1 captures async input
            sync_reg1 <= async_in;
            // ↑ Διαβάζει async_in (μπορεί να γίνει metastable)

            // PIPELINE STAGE 2: FF2 captures FF1 output
            sync_reg2 <= sync_reg1;
            // ↑ Διαβάζει την ΠΑΛΙΑ τιμή του sync_reg1
            //   (όχι τη νέα που μόλις υπολογίστηκε!)
            //   Αυτό δημιουργεί PIPELINE με 1 cycle καθυστέρηση
            //   ανά stage.

            // ΓΙΑΤΙ PIPELINE;
            // ───────────────
            // Cycle N:   sync_reg1 = async_in[N]
            //            sync_reg2 = sync_reg1[N-1]  ← παλιά τιμή!
            //
            // Cycle N+1: sync_reg1 = async_in[N+1]
            //            sync_reg2 = sync_reg1[N]    ← από προηγ. cycle
            //
            // Αποτέλεσμα: Τα δεδομένα "ρέουν" από FF1 → FF2
            //             με 1 cycle delay ανά stage
            //             ΣΥΝΟΛΙΚΗ ΚΑΘΥΣΤΕΡΗΣΗ = 2 cycles
        end
    end
    
    // ═══════════════════════════════════════════════════════════════════
    // OUTPUT ASSIGNMENT
    // ═══════════════════════════════════════════════════════════════════
    //
    // ⚠️ ΣΗΜΑΝΤΙΚΟ: Αυτό είναι CONTINUOUS assignment, ΟΧΙ sequential!
    //               Τρέχει ΣΥΝΕΧΩΣ (combinational logic)
    //               sync_out αλλάζει ΑΜΕΣΩΣ όταν αλλάζει sync_reg2
    //
    assign sync_out = sync_reg2;
    // ↑ Απλά συνδέει το sync_reg2 στην έξοδο
    //   ΔΕΝ προσθέτει καθυστέρηση!

endmodule

//═══════════════════════════════════════════════════════════════════════════
// ΠΑΡΑΔΕΙΓΜΑ ΧΡΗΣΗΣ:
//═══════════════════════════════════════════════════════════════════════════
//
// Time (ns):   0    10   20   30   40   50
//              ↓    ↓    ↓    ↓    ↓    ↓
// clk_i:       ┐  ┌─┐  ┌─┐  ┌─┐  ┌─┐  ┌─
//              └──┘ └──┘ └──┘ └──┘ └──┘ └──
// Cycle:       0    1    2    3    4    5
//
// async_in:    0 ───────┐              ┌──── (αλλάζει @ 15ns - μέσα στον cycle!)
//                       └──────────────┘
//
// @ Cycle 1 (posedge @ 10ns):
//   always_ff τρέχει:
//     sync_reg1 <= async_in;  // sync_reg1 = 0 (ακόμα!)
//     sync_reg2 <= sync_reg1; // sync_reg2 = 0
//
// @ Cycle 2 (posedge @ 20ns):
//   always_ff τρέχει ΠΑΛΙ:
//     sync_reg1 <= async_in;  // sync_reg1 = 1 ✅ (τώρα βλέπει το 1)
//     sync_reg2 <= sync_reg1; // sync_reg2 = 0 (παλιά τιμή του sync_reg1)
//
// @ Cycle 3 (posedge @ 30ns):
//   always_ff τρέχει ΠΑΛΙ:
//     sync_reg1 <= async_in;  // sync_reg1 = 1
//     sync_reg2 <= sync_reg1; // sync_reg2 = 1 ✅ (τώρα βλέπει το 1)
//
// sync_out = sync_reg2 = 1 ✅ (συγχρονισμένο μετά από 2 cycles!)
//
//═══════════════════════════════════════════════════════════════════════════
