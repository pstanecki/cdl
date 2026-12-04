`timescale 1ns / 10ps

module activation 
import float_pkg::*;(
input logic[7:0] inputs,
input logic[1:0] activation_mode,

input logic clk,
input logic n_rst,
output logic[7:0] outs
);


logic[15:0] n_activation;
float16 n1;
assign n1.mantissa=0;
assign n1.exponent = 15;
assign n1.sign_bit=0;
// logic[15:0] systolic = {~x[15], x[14:0]};
// float_comparison(systolic, 0, res); //res >0 means 
float16 constant;
assign constant.mantissa = 0;
assign constant.exponent =-2+15;
assign constant.sign_bit =0;
// = float16(
//     .manstissa=10'b0010_00000,s
//     .sign_bit=0,
    
//     );//I think this is one afourth?
float16 res, outputs,ins;
float_conversion fc(.f8_in(inputs),.f16_out(ins),  .f16_in(outputs), .f8_out(outs));
float_multiplication m1(.in1(constant), .in2(ins),.out(res));

always_ff @(posedge clk, negedge n_rst)begin 
    if(!n_rst)begin 
        outputs <= n_activation;
    end else begin 
        outputs <=n_activation;
   end
end

always_comb begin
    case(activation_mode)
        0: begin 
            if(ins.sign_bit== 0) begin 
                n_activation = ins;
            end
            else begin
                n_activation = 0;
            end

        end
        1:begin 
            if (ins.sign_bit==0) begin 
            n_activation = n1;
            end  else begin
                n_activation=  0;
            end
        end
        2: begin 
            n_activation = ins;
           
        end
        3: begin 
             if(ins.sign_bit ==0)begin
                n_activation = ins;
            end
            else begin 
                n_activation = res;
            end
        end

    endcase
   


end 


endmodule

