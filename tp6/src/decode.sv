// ==============================================================================
// File: decode.sv
// Description: Main Decoder and ALU Decoder for Enhanced Single-Cycle ARM
// Author: Tecnicas Digitales II - UTN FRC
// Reference: Digital Design and Computer Architecture (ARM Edition) - Harris & Harris
//
// Modifications:
//   - Added NoWrite output to inhibit register write for CMP and TST
//   - Extended ALUControl to 3 bits (ADD, SUB, AND, ORR, EOR, BIC)
//   - Updated PC Logic to ensure CMP/TST with Rd=15 does not cause unwanted branch
// ==============================================================================

`timescale 1ns/1ps

module decode(
    input  logic [1:0] Op,
    input  logic [5:0] Funct,
    input  logic [3:0] Rd,
    output logic [1:0] FlagW,
    output logic       PCS, RegW, MemW, NoWrite,
    output logic       MemtoReg, ALUSrc,
    output logic [1:0] ImmSrc, RegSrc,
    output logic [2:0] ALUControl
);

  logic [9:0] controls;
  logic       Branch, ALUOp;

  // Main Decoder
  always_comb begin
    case (Op)
      // Data-processing immediate
      2'b00: if (Funct[5]) controls = 10'b00_00_1_0_1_0_0_1;
             else          controls = 10'b00_00_0_0_1_0_0_1; // DP register
      // LDR
      2'b01: if (Funct[0]) controls = 10'b00_01_1_1_1_0_0_0;
             else          controls = 10'b10_01_1_1_0_1_0_0; // STR
      // Branch (B)
      2'b10:               controls = 10'b01_10_1_0_0_0_1_0;
      default:             controls = 10'bx;
    endcase
  end

  assign {RegSrc, ImmSrc, ALUSrc, MemtoReg,
          RegW, MemW, Branch, ALUOp} = controls;

  // ALU Decoder
  always_comb begin
    if (ALUOp) begin
      case (Funct[4:1])
        4'b0100: begin ALUControl = 3'b000; NoWrite = 1'b0; end // ADD
        4'b0010: begin ALUControl = 3'b001; NoWrite = 1'b0; end // SUB
        4'b0000: begin ALUControl = 3'b010; NoWrite = 1'b0; end // AND
        4'b1100: begin ALUControl = 3'b011; NoWrite = 1'b0; end // ORR
        4'b0001: begin ALUControl = 3'b100; NoWrite = 1'b0; end // EOR
        4'b1110: begin ALUControl = 3'b101; NoWrite = 1'b0; end // BIC
        4'b1010: begin ALUControl = 3'b001; NoWrite = 1'b1; end // CMP (SUB without register write)
        4'b1000: begin ALUControl = 3'b010; NoWrite = 1'b1; end // TST (AND without register write)
        default: begin ALUControl = 3'bxxx; NoWrite = 1'bx; end
      endcase

      // Flag update logic:
      // FlagW[1] updates N and Z (when S-bit / Funct[0] is set)
      // FlagW[0] updates C and V (only for arithmetic instructions: ADD, SUB, CMP)
      FlagW[1] = Funct[0];
      FlagW[0] = Funct[0] & (ALUControl == 3'b000 | ALUControl == 3'b001);
    end else begin
      ALUControl = 3'b000; // ADD for address computation (LDR / STR)
      FlagW      = 2'b00;
      NoWrite    = 1'b0;
    end
  end

  // PC Logic: writing to R15 triggers branch unless write is inhibited
  assign PCS = ((Rd == 4'b1111) & RegW & ~NoWrite) | Branch;

endmodule
