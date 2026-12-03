// ==============================================================================
// File: testbench.sv
// Description: Testbench for Enhanced Single-Cycle ARM Processor
// Author: Tecnicas Digitales II - UTN FRC
// Reference: Digital Design and Computer Architecture (ARM Edition) - Harris & Harris
//
// Verification scope:
//   - Baseline instructions (ADD, SUB, AND, ORR, SUBS, B, BEQ, BGE, ADDLT, STR, LDR)
//   - CMP instruction (immediate, register, flag validation, write-inhibit)
//   - Barrel Shifter (LSL, LSR, ASR, ROR)
//   - EOR instruction (immediate, register with shift)
//   - TST instruction (immediate, flag validation, write-inhibit)
//   - BIC instruction (immediate)
// ==============================================================================

`timescale 1ns/1ps

module testbench();

  logic        clk;
  logic        reset;

  logic [31:0] WriteData, DataAdr;
  logic        MemWrite;

  // Instantiate device under test
  top dut(clk, reset, WriteData, DataAdr, MemWrite);

  // Initialize test and reset sequence
  initial begin
    $dumpfile("ondas.vcd");
    $dumpvars(0, dut);

    reset <= 1;
    #22;
    reset <= 0;
  end

  // Watchdog timer to prevent hang
  initial begin
    #10000;
    $display("[ERROR] Simulation timed out! Exiting.");
    $finish;
  end

  // Generate clock (period = 10ns, 100MHz)
  always begin
    clk <= 1; #5;
    clk <= 0; #5;
  end

  // Check results on negedge of clock
  always @(negedge clk) begin
    if (MemWrite) begin
      if (DataAdr === 96 & WriteData === 7) begin
        $display("[PASS] Baseline memory write at address 96: Data = %0d", WriteData);
      end else if (DataAdr === 100 & WriteData === 7) begin
        $display("[SUCCESS] Simulation succeeded! All tests passed (CMP, Shifter, TST, EOR).");
        $display("          Written value %0d to address 100 (0x64).", WriteData);
        $finish;
      end else if (DataAdr === 100 & WriteData !== 7) begin
        $display("[FAILURE] Simulation failed! Error code %0d written to address 100.", WriteData);
        $finish;
      end else if (DataAdr !== 96 & DataAdr !== 100) begin
        $display("[FAILURE] Simulation failed! Unexpected write to address %0d with data %0d.", DataAdr, WriteData);
        $finish;
      end
    end
  end

endmodule
