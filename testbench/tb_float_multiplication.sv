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
 

module tb_float_multiplication
();

    localparam CLK_PERIOD = 10ns;
    localparam BIAS_8 = 7;
    localparam BIAS= 15;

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


   
    float_16 in1, in2;
    float_16 out1;
    float_multiplication fa1(.in1(in1), .in2(in2), .out(out1));
    initial begin

        // 1
        // 1*1 =1, exp 1
        in1.exponent  = 0+BIAS;
        in1.mantissa = 0;
        in1.sign_bit = 0;
        in2.exponent  = -2+BIAS;
        in2.mantissa = 0;
        in2.sign_bit = 0;
        #10ns;
        // 2*1 different bases
        in1.exponent  = 1+BIAS;
        in1.mantissa = 0;
        in1.sign_bit = 0;
        in2.exponent  = 1+BIAS;
        in2.mantissa = 0;
        in2.sign_bit = 0;
        #10ns;

        // mantissa, same base  3*3
         in1.exponent  =1+BIAS;
        in1.mantissa = 10'd512;
        in1.sign_bit = 0;
        in2.exponent  = 1+BIAS;
        in2.mantissa = 10'd512;
        in2.sign_bit = 0;
        // output should be 
        #10ns;
        
        $finish;
    end
endmodule

/* verilator coverage_on */

