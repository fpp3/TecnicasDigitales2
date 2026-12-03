// ==============================================================================
// File: datapath.sv
// Description: Enhanced Datapath for Single-Cycle ARM Processor
// Author: Tecnicas Digitales II - UTN FRC
// Reference: Digital Design and Computer Architecture (ARM Edition) - Harris & Harris
//
// Modifications:
//   - Integrated barrel shifter on the second register operand (RD2 / WriteData)
//   - ALUSrc multiplexer selects between shifted register value and immediate
//   - Extended ALUControl to 3 bits for ALU
// ==============================================================================

`timescale 1ns/1ps

module datapath(
    input  logic        clk, reset,
    input  logic [1:0]  RegSrc,
    input  logic        RegWrite,
    input  logic [1:0]  ImmSrc,
    input  logic        ALUSrc,
    input  logic [2:0]  ALUControl,
    input  logic        MemtoReg,
    input  logic        PCSrc,
    output logic [3:0]  ALUFlags,
    output logic [31:0] PC,
    input  logic [31:0] Instr,
    output logic [31:0] ALUResult, WriteData,
    input  logic [31:0] ReadData
);

  logic [31:0] PCNext, PCPlus4, PCPlus8;
  logic [31:0] ExtImm, SrcA, SrcB, Result;
  logic [31:0] ShiftedWriteData;
  logic [3:0]  RA1, RA2;

  // Next PC logic
  mux2 #(32)  pcmux(PCPlus4, Result, PCSrc, PCNext);
  flopr #(32) pcreg(clk, reset, PCNext, PC);
  adder #(32) pcadd1(PC, 32'b100, PCPlus4);
  adder #(32) pcadd2(PCPlus4, 32'b100, PCPlus8);

  // Register file logic
  mux2 #(4)   ra1mux(Instr[19:16], 4'b1111, RegSrc[0], RA1);
  mux2 #(4)   ra2mux(Instr[3:0], Instr[15:12], RegSrc[1], RA2);
  regfile     rf(clk, RegWrite, RA1, RA2,
                 Instr[15:12], Result, PCPlus8,
                 SrcA, WriteData);
  mux2 #(32)  resmux(ALUResult, ReadData, MemtoReg, Result);
  extend      ext(Instr[23:0], ImmSrc, ExtImm);

  // Barrel Shifter logic connected to RD2 / WriteData
  shifter     sh(WriteData, Instr[11:7], Instr[6:5], ShiftedWriteData);

  // ALU input multiplexer selects between shifted register operand and immediate
  mux2 #(32)  srcbmux(ShiftedWriteData, ExtImm, ALUSrc, SrcB);

  // ALU logic
  alu         alu(SrcA, SrcB, ALUControl, ALUResult, ALUFlags);

endmodule
