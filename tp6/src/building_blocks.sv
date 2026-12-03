// ==============================================================================
// File: building_blocks.sv
// Description: Generic building blocks for Single-Cycle ARM Processor
// Author: Tecnicas Digitales II - UTN FRC
// Reference: Digital Design and Computer Architecture (ARM Edition) - Harris & Harris
// ==============================================================================

`timescale 1ns/1ps

module adder #(parameter WIDTH=8)(
    input  logic [WIDTH-1:0] a, b,
    output logic [WIDTH-1:0] y
);
  assign y = a + b;
endmodule

module flopenr #(parameter WIDTH=8)(
    input  logic             clk, reset, en,
    input  logic [WIDTH-1:0] d,
    output logic [WIDTH-1:0] q
);
  always_ff @(posedge clk, posedge reset) begin
    if (reset)   q <= '0;
    else if (en) q <= d;
  end
endmodule

module flopr #(parameter WIDTH=8)(
    input  logic             clk, reset,
    input  logic [WIDTH-1:0] d,
    output logic [WIDTH-1:0] q
);
  always_ff @(posedge clk, posedge reset) begin
    if (reset) q <= '0;
    else       q <= d;
  end
endmodule

module mux2 #(parameter WIDTH=8)(
    input  logic [WIDTH-1:0] d0, d1,
    input  logic             s,
    output logic [WIDTH-1:0] y
);
  assign y = s ? d1 : d0;
endmodule

module regfile(
    input  logic        clk,
    input  logic        we3,
    input  logic [3:0]  ra1, ra2, wa3,
    input  logic [31:0] wd3, r15,
    output logic [31:0] rd1, rd2
);

  logic [31:0] rf[14:0];

  // Three-ported register file
  // Read two ports combinationally
  // Write third port on rising edge of clock
  // Register 15 reads PC+8
  always_ff @(posedge clk) begin
    if (we3) rf[wa3] <= wd3;
  end

  assign rd1 = (ra1 == 4'b1111) ? r15 : rf[ra1];
  assign rd2 = (ra2 == 4'b1111) ? r15 : rf[ra2];

endmodule

module extend(
    input  logic [23:0] Instr,
    input  logic [1:0]  ImmSrc,
    output logic [31:0] ExtImm
);

  always_comb begin
    case (ImmSrc)
      2'b00:   ExtImm = {24'b0, Instr[7:0]};                  // 8-bit unsigned immediate
      2'b01:   ExtImm = {20'b0, Instr[11:0]};                 // 12-bit unsigned immediate (LDR/STR)
      2'b10:   ExtImm = {{6{Instr[23]}}, Instr[23:0], 2'b00}; // 24-bit shifted branch immediate
      default: ExtImm = 32'bx;
    endcase
  end

endmodule
