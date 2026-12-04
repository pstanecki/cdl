
/* verilator coverage_on */

`timescale 1ns / 10ps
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
module tb_activation;
    logic [7:0] inputs;
    logic [1:0] activation_mode;
    logic [7:0] outs;
    int errors = 0;

    localparam BIAS = 7;
    localparam CLK_PERIOD = 100ns;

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



    activation DUT (.*);

    task check(input logic [1:0] mode,  input float_8 x, input float_8 expected, input string name);
        @(negedge clk);
        activation_mode = mode;
        inputs = x;
        @(posedge clk);
        @(posedge clk);
        #(1ns);
        $display("got  %d", outs);
        $display("expected  %d", expected);
     
        if (outs !== expected) begin
            $error("%s: mode=%0d in=%h expected=%h got=%h",
                   name, mode, x, expected, outs);
            errors++;
        end else
            $display("PASS %s: mode=%0d in=%h out=%h", name, mode, x, outs);
    endtask
    
    float_8 n0125, n025, nn2,nan,
    n05,nn05, n1, nn1, n2, n3, n4, n8,n16, n64;

    initial begin
        reset_dut();
         n0125=0;
        n025=0;
        n05=0;
        n1=0;
        n2=0;
        n4=0;
        n8=0;
        n16=0;
        n64=0;
        nan = 0;

        nan.exponent = 4'b1111;
        nan.mantissa =1;
        n0125.exponent = -3+BIAS;
        n025.exponent=-2+BIAS;
        n05.exponent=-1+BIAS;
        nn05=n05;
        nn05.sign_bit=1;
        n1.exponent = BIAS;
        nn1=n1;
        nn1.sign_bit=1;
        n2.exponent = 1+BIAS;
        nn2=n2;
        nn2.sign_bit=1;
        n3.exponent = 1+BIAS;
        n3.mantissa =3'd4;
        n4.exponent = 2+BIAS;
        n8.exponent = 3+BIAS;
        n16.exponent = 4+BIAS;
        n64.exponent =6+BIAS;

        
        n_rst = 0; inputs = 0; 
        activation_mode = 0;
        repeat (3) @(negedge clk);
        n_rst = 1;

        // Mode 0: ReLU  (positive passes, negative -> 0)
        check(2'd0, n1,    n1,  "relu +1.0");
        check(2'd0, n2,    n2,  "relu +2.0");
        check(2'd0, nn1,  0, "relu -1.0");
        check(2'd0, nn05, 0, "relu -0.5");

        // Mode 1: Binary  (positive -> 1.0, negative -> 0)
        // Zero input is left out: confirm with your spec whether 0 maps to 0 or 1.
        check(2'd1, n1,    n1,  "binary +1.0");
        check(2'd1, n2,    n1,  "binary +2.0");
        check(2'd1, nn1,  0, "binary -1.0");

        // Mode 2: Identity
        check(2'd2, n1,    n1,    "identity +1.0");
        check(2'd2, 0,   0,   "identity 0");

        // Mode 3: Leaky ReLU, alpha = 1/4
        check(2'd3, n1,    n1,     "leaky +1.0");
        check(2'd3, n2,    n2,     "leaky +2.0");
        // check(2'd3, NEG_4,  NEG_1,   "leaky -4.0 -> -1.0");
        check(2'd3, nn2,  nn05,  "leaky -2.0 -> -0.5");
        // check(2'd3, NEG_1P5, NEG_P375, "leaky -1.5 -> -0.375");


        $finish;
    end
endmodule

