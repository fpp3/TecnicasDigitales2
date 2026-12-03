// ==============================================================================
// File: shifter.sv
// Description: Barrel Shifter for ARM Single-Cycle Processor
// Author: Tecnicas Digitales II - UTN FRC
// Reference: Digital Design and Computer Architecture (ARM Edition) - Harris & Harris
//
// Supports standard shift operations:
//   2'b00: LSL (Logical Shift Left)
//   2'b01: LSR (Logical Shift Right)
//   2'b10: ASR (Arithmetic Shift Right - sign extended)
//   2'b11: ROR (Rotate Right)
// ==============================================================================

`timescale 1ns/1ps

module shifter(
    input  logic [31:0] a,
    input  logic [4:0]  shamt5,
    input  logic [1:0]  sh,
    output logic [31:0] y
);

  always_comb begin
    case (sh)
      2'b00: y = a << shamt5;                                // LSL
      2'b01: y = a >> shamt5;                                // LSR
      2'b10: y = {{32{a[31]}}, a} >> shamt5;                 // ASR
      2'b11: y = (shamt5 == 5'b0) ? a : ({a, a} >> shamt5); // ROR
      default: y = 32'bx;
    endcase
  end

endmodule
