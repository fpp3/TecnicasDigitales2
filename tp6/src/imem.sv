// ==============================================================================
// File: imem.sv
// Description: Instruction Memory for ARM Processor (loaded from memfile.dat)
// Author: Tecnicas Digitales II - UTN FRC
// ==============================================================================

`timescale 1ns/1ps

module imem(
    input  logic [31:0] a,
    output logic [31:0] rd
);

  logic [31:0] RAM[0:127];

  initial begin
`ifndef SYNTHESIS
    $readmemh("memfile.dat", RAM);
`endif
  end

  assign rd = RAM[a[31:2]]; // Word aligned

endmodule
