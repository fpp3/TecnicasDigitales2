// ==============================================================================
// File: dmem.sv
// Description: Data Memory for ARM Processor
// Author: Tecnicas Digitales II - UTN FRC
// ==============================================================================

`timescale 1ns/1ps

module dmem(
    input  logic        clk, we,
    input  logic [31:0] a, wd,
    output logic [31:0] rd
);

  logic [31:0] RAM[0:127];

  assign rd = RAM[a[31:2]]; // Word aligned

  always_ff @(posedge clk) begin
    if (we) RAM[a[31:2]] <= wd;
  end

endmodule
