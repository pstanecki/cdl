`timescale 1ns / 10ps
/* verilator lint_off MODDUP */
module bias_adder (
 input logic[7:0] x,
 input logic[7:0] bias,
 output logic[7:0] outputs
);
 logic[15:0] out16, x16,bias16;

float_conversion conv1(.f8_in(x),.f16_in(out16), .f16_out(x16), .f8_out(outputs));
/* verilator lint_off PINMISSING */
float_conversion conv2(.f8_in(bias), .f16_out(bias16));
/* verilator lint_on PINMISSING */
float_addition_16 a1(.in1(x16),.in2(bias16), .out(out16));


endmodule

