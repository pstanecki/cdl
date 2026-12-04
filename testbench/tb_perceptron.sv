`timescale 1ns / 10ps
/* verilator coverage_off */


// package float_pkg;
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
// endpackage 

module tb_perceptron ();
    // 100 mhz
    localparam CLK_PERIOD = 10ns;
    localparam BIAS = 7;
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


    float_8 previous_sum;
     float_8 weight;
     float_8 x;
     logic load;
     logic[7:0] x_out;
     logic[7:0] out;

// typedef struct packed {
//     logic[2:0] mantissa;
//     logic[3:0] exponent;
//     logic sign_bit;

// }float8;


    // bus model tasks
    perceptron pe(.*);
    
    initial begin
        reset_dut();
        previous_sum = 0;
        weight =0;
        load =1;
        n_rst =1;
        x=0;
    
        // load a weight
        @(posedge clk);
        // 2, we assume a bias of 1
        weight.sign_bit =0;
        weight.mantissa =0;
        weight.exponent =1+BIAS;

        @(posedge clk);
        // check to see if output is still 0
        @(posedge clk);
        // input 1, should get the same result (2)
        load= 0;
        x.mantissa =0;
        x.exponent =0+BIAS;
        x.sign_bit =0;
        @(posedge clk);
        // input -1, should get  (-2)
        x.mantissa =0;
        x.exponent =0+BIAS;
        x.sign_bit =1;

        @(posedge clk);
        // input a 9, should get 18
        x.mantissa =3'd7; //should give
        x.exponent =3+BIAS; 
        x.sign_bit =0;
        //18 is exp=5

        @(posedge clk);
        // input a bias 1, should get 19
        load=1;
        previous_sum.mantissa=  0;
        previous_sum.exponent=  0+BIAS;
        previous_sum.sign_bit=  0;
       @(posedge clk);
       @(posedge clk);
        //18 is exp=5
        $finish;
    end
endmodule

/* verilator coverage_on */

