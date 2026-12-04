`timescale 1ns / 10ps
/* verilator coverage_off */


typedef struct packed{
    logic[9:0] mantissa;
    logic[4:0] exponent;
    logic sign_bit;

}float_16;
typedef struct packed {
    logic[2:0] mantissa;
    logic[3:0] exponent;
    logic sign_bit;

}float_8;
 

module tb_bias_adder
();

    localparam CLK_PERIOD = 20ns;

    logic clk, n_rst;

    // clockgen
    always begin
        clk = 0;
        #(CLK_PERIOD / 2.0);
        clk = 1;
        #(CLK_PERIOD / 2.0);
    end

    task reset_dut;
    begin
        n_rst = 0;
        @(posedge clk);
        @(posedge clk);
        @(negedge clk);
        n_rst = 1;
        @(negedge clk);
        @(negedge clk);
    end
    endtask


   
    float_8 in1, bias;
    float_8 out1;
    // float_multiplication fa1(.in1(in1), .in2(in2), .out(out1));
    bias_adder ba(.x(in1), bias(in2), outputs);
    initial begin
         
         @(posedge clk);
        $finish;
    end
endmodule

/* verilator coverage_on */

