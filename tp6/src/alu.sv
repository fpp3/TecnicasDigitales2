// ==============================================================================
// File: alu.sv
// Description: Enhanced 32-bit ALU for ARM Single-Cycle Processor
// Author: Tecnicas Digitales II - UTN FRC
// Reference: Digital Design and Computer Architecture (ARM Edition) - Harris & Harris
//
// ALUControl encodings (3 bits):
//   3'b000: ADD  (Result = a + b)
//   3'b001: SUB  (Result = a - b) -> used for SUB and CMP
//   3'b010: AND  (Result = a & b) -> used for AND and TST
//   3'b011: ORR  (Result = a | b)
//   3'b100: EOR  (Result = a ^ b)
//   3'b101: BIC  (Result = a & ~b)
//
// ALUFlags:
//   ALUFlags[3] = N (Negative: Result[31])
//   ALUFlags[2] = Z (Zero: Result == 0)
//   ALUFlags[1] = C (Carry: arithmetic sum[32])
//   ALUFlags[0] = V (Overflow: two's complement arithmetic overflow)
// ==============================================================================

`timescale 1ns/1ps

module alu(
    input  logic [31:0] a, b,
    input  logic [2:0]  ALUControl,
    output logic [31:0] Result,
    output logic [3:0]  ALUFlags
);

  logic neg, zero, carry, overflow;
  logic [31:0] condinvb;
  logic [32:0] sum;
  logic        is_arith;

  // Invert second operand when ALUControl[0] is 1 (SUB / CMP)
  assign condinvb = ALUControl[0] ? ~b : b;
  assign sum      = a + condinvb + ALUControl[0];

  always_comb begin
    case (ALUControl)
      3'b000,
      3'b001:  Result = sum[31:0];      // ADD / SUB (and CMP)
      3'b010:  Result = a & b;          // AND (and TST)
      3'b011:  Result = a | b;          // ORR
      3'b100:  Result = a ^ b;          // EOR
      3'b101:  Result = a & ~b;         // BIC
      default: Result = 32'bx;
    endcase
  end

  // C and V are arithmetic flags (generated for ADD, SUB, CMP)
  assign is_arith = (ALUControl[2:1] == 2'b00);

  assign neg      = Result[31];
  assign zero     = (Result == 32'b0);
  assign carry    = is_arith & sum[32];
  assign overflow = is_arith &
                    ~(a[31] ^ b[31] ^ ALUControl[0]) &
                    (a[31] ^ sum[31]);

  assign ALUFlags = {neg, zero, carry, overflow};

endmodule
