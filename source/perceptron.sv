`timescale 1ns / 10ps

module perceptron (
input logic[7:0]  x,

input logic[7:0] previous_sum,
input logic[7:0] weight,
input logic load,
output logic[7:0] x_out,
output logic[7:0] out,  
input logic clk,
input logic n_rst
);

logic[15:0] previous_sum_16, weight_16, x16;
logic[15:0] var1, var2;
logic[7:0] var3, n_out;
/* verilator lint_off PINMISSING */
float_conversion conv1(.f8_in(previous_sum),.f16_out(previous_sum_16));
float_conversion conv2(.f8_in(weight),.f16_out(weight_16));
float_conversion conv3(.f8_in (x),.f16_out(x16));
float_conversion conv4(.f16_in(var2), .f8_out(var3));

/* verilator lint_on PINMISSING */
float_multiplication m1(.in1(weight_16), .in2(x16), .out(var1));
float_addition_16 a1(.in1(var1), .in2(previous_sum_16), .out(var2) );


always_ff @(posedge clk, negedge n_rst)begin 
    if(!n_rst)begin 
        out <= 0 ;
        x_out<=0;
    end else begin 
        out <= n_out;
        x_out<= x;
    end
end

always_comb begin 
    if(!load)begin 
        n_out = var3;
    end else begin 
        n_out = out;
    end 
end


endmodule

