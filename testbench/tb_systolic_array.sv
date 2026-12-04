`timescale 1ns / 10ps
/* verilator coverage_off */

// /* verilator lint_off DECLFILENAME */
// /* verilator lint_off MODDUP */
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

module tb_systolic_array ();

    localparam CLK_PERIOD = 20ns;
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


    // bus model tasks
    // task reset_model;
    // begin
    //     model_reset = 1'b1;
    //     #(0.1);
    //     model_reset = 1'b0;
    // end
    // endtask
    
    // task load_weights;
    //     input logic [7:0] weights[8][8];
        
    // begin
    //     load =1;
    //     for(int i =0; i < 8;i++)begin
    //         for(int j = 0; j<8;j++)begin
    //           inputs[j*8+:8] = weights[j][7-i];
    //         end
    //         @(posedge clk);
    //     end
    // end
    // endtask
    

    // task run_inputs;
    //     input logic [63:0] inp;
    //     input logic wait_end
    // begin
    //     if(wait_end)begin
    //         for(int i  =7; i >=0;i++)begin
    //             inputs =0;
    //             inputs[8*i-1+:8]=inp[8*i-1+:8];
    //             @(posedge clk);
    //         end
            
    //     end else begin 
    //         inputs =0;
    //         inputs[8*i-1+:8]=inp[8*i-1+:8];
    //     end
    // end
    // endtask

logic [63:0] inputs;
logic [63:0] outputs;
    logic load;

 task  load_weights(
input logic [7:0] w [8][8]
);
        for (int i = 0; i < 8; i++) begin
            @(negedge clk);
            load = 1;
            for (int j = 0; j < 8; j++)
                inputs[j*8 +: 8] = w[j][7-i];
        end
        @(negedge clk);
        load = 0;
        inputs = 0;
    endtask

    // x[v][r] = element r of input vector v; row r is delayed by r cycles
    task  run_inputs(
    input logic [7:0] x [8][8], 
    input int nvec
    );
    load = 0;
         for (int i = 0; i < nvec; i++) begin
            @(negedge clk);
            for (int j = 0; j < 8; j++)
                inputs[j*8 +: 8] = x[j][7-i];
        end
        @(negedge clk);
        
        inputs = 0;
    endtask

    logic [7:0] w [8][8];
    logic [7:0] x [8][8];
    float_8 n0125, n025, nn2,nan, n05,nn05, n1, nn1, n2, n3, n4, n8,n16, n64;

systolic_array s(.*);

initial begin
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

        n_rst = 0; 
        load = 0; 
        inputs = 0;
        reset_dut();
        n_rst = 1;

        // logic [7:0] mem_init [8][8] = '{
        w ='{
            '{n1, 0, 0,  0, 0,  0, 0,  0},
            '{0,  n1, 0,  0, 0,  0, 0,  0},
            '{0, 0, n1,  0, 0,  0, 0,  0},
            '{0, 0, 0,  n1, 0,  0, 0,  0},
            '{0, 0, 0,  0, n1,  0, 0,  0},
            '{0, 0, 0,  0, 0,  n1, 0,  0},
            '{0, 0, 0,  0, 0,  0, n1,  0},
            '{0, 0, 0,  0, 0,  0, 0, n1}
        };
        // w ='{
        //     '{0, 0, 0,  0, 0,  0, 0,  0},
        //     '{0,  0, 0,  0, 0,  0, 0,  0},
        //     '{0, 0, 0,  0, 0,  0, 0,  0},
        //     '{0, 0, 0,  0, 0,  0, 0,  0},
        //     '{0, 0, 0,  0, 0,  0, 0,  0},
        //     '{0, 0, 0,  0, 0,  0, 0,  0},
        //     '{0, 0, 0,  0, 0,  0, 0,  0},
        //     '{0, 0, 0,  0, 0,  0, 0, 0}
        // };
        x ='{
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0,0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0}
        };
        load_weights(w);
        run_inputs(x, 8);
        repeat (30) @(negedge clk);   // outputs also appear skewed; check the waveform
        

        w ='{
            '{n1, 0, 0,  0, 0,  0, 0,  0},
            '{0,  n1, 0,  0, 0,  0, 0,  0},
            '{0, 0, n1,  0, 0,  0, 0,  0},
            '{0, 0, 0,  n1, 0,  0, 0,  0},
            '{0, 0, 0,  0, n1,  0, 0,  0},
            '{0, 0, 0,  0, 0,  n1, 0,  0},
            '{0, 0, 0,  0, 0,  0, n1,  0},
            '{0, 0, 0,  0, 0,  0, 0, n1}
        };
        x ='{
            '{n1, 0, 0,  0, 0,  0, 0,  0},
            '{0, n1, 0,  0, 0,  0, 0,  0},
            '{0, 0, n1,  0, 0,  0, 0,  0},
            '{0, 0, 0,  n1, 0,  0, 0,  0},
            '{0, 0, 0,  0, n1,  0, 0,  0},
            '{0, 0, 0,  0, 0,  n1, 0,  0},
            '{0, 0, 0,  0, 0,  0, n1,  0},
            '{0, 0, 0,  0, 0,  0, 0,  n1}
        };
        load_weights(w);
        run_inputs(x, 8);
        repeat (30) @(negedge clk);   // outputs also appear skewed; check the waveform
        

         // logic [7:0] mem_init [8][8] = '{
        w ='{
            '{n4, 0, 0,  0, 0,  0, 0,  0},
            '{0, n1, 0,  0, 0,  0, 0,  0},
            '{0, 0, n1,  0, 0,  0, 0,  0},
            '{0, 0, 0, n1, 0,  0, 0,  0},
            '{0, 0, 0,  0, n1,  0, 0,  0},
            '{0, 0, 0,  0, 0,  n1, 0,  0},
            '{0, 0, 0,  0, 0,  0, n1,  0},
            '{0, 0, 0,  0, 0,  0, 0,  n1}
        };
        x ='{
            '{n1, 0, 0,  0, 0,  0, 0,  0},
            '{0, n1, 0,  0, 0,  0, 0,  0},
            '{0, 0, n1,  0, 0,  0, 0,  0},
            '{0, 0, 0, n1, 0,  0, 0,  0},
            '{0, 0, 0,  0, n1,  0, 0,  0},
            '{0, 0, 0,  0, 0,  n2, 0,  0},
            '{0, 0, 0,  0, 0,  0, n1,  0},
            '{0, 0, 0,  0, 0,  0, 0,  n1}
        };
        load_weights(w);
        run_inputs(x, 8);
        repeat (60) @(negedge clk);   // outputs also appear skewed; check the waveform
        
          // logic [7:0] mem_init [8][8] = '{
        w ='{
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  n3, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  0, 0,  0}
        };
        x ='{
            '{n1, 0, 0,  0, 0,  0, 0,  0},
            '{0, n1, 0,  0, 0,  0, 0,  0},
            '{0, 0, n1,  0, 0,  0, 0,  0},
            '{0, 0, 0,  n1, 0,  0, 0,  0},
            '{0, 0, 0,  0, n1,  0, 0,  0},
            '{0, 0, 0,  0, 0,  n2, 0,  0},
            '{0, 0, 0,  0, 0,  0, n1,  0},
            '{0, 0, 0,  0, 0,  0, 0,  n1}
        };
        load_weights(w);
        run_inputs(x, 8);
        repeat (30) @(negedge clk);   // outputs also appear skewed; check the waveform


        x='{
            '{0, 0, 0,  0, n1,  n64, n1,  n16},
            '{0, 0, 0,  0, n2,  n64, n1,  n05},
            '{0, 0, 0,  0, nn1,  n64, nan,  n05},
            '{0, 0, 0,  0, n05,  n64, n1,  n05},
            '{0, 0, 0,  0, n3,  0, n1,  n05},
            '{0, 0, 0,  0, nn2,  0, n1,  n05},
            '{0, 0, 0,  0, n025,  0, n1,  n05},
            '{0, 0, 0,  0, n4,  0, n1,  n05}
        };
        w ='{
            '{n1, n1, n1,  n1, n1,  n1, n1, n1},
            '{n05, n05, n05,  n05, n05,  n05, n05,  n05},
            '{n1,nn1, n1,  nn1, n1, nn1, n1,  nn1},
            '{n025, n025, n025,  n025, n025,  n025, n025,  n025},
            '{n2, nn05, 0,  0, 0,  0, 0,  0},
            '{0, 0, 0,  0, 0,  n1, n1,  n1},
            '{nn05, nn05, nn05,  nn05, nn05, nn05, nn05,nn05},
            '{n0125, n025, n05,  n1, n2,  n4, n8,  n16}
        };
        load_weights(w);
        run_inputs(x, 8);
        repeat (30) @(negedge clk);   // outputs also appear skewed; check the waveform
         $finish;
        
    end
endmodule

/* verilator coverage_on */

