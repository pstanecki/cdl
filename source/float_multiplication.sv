// typedef struct{
//     logic[9:0] manstissa;
//     logic[4:0] exponent;
//     logic sign_bit;

// }float16;
// typedef struct{
//     logic[2:0] mantissa;
//     logic[3:0] exponent;
//     logic sign_bit;

// }float8;

module float_multiplication 
import float_pkg::*;(
input logic[15:0] in1,
input logic[15:0] in2,
output logic[15:0] out
); 
    // logic[4:0] mid_exponent;

    logic[7:0] exp_sum;
    /* verilator lint_off UNUSEDSIGNAL */
    /* verilator lint_off UNDRIVEN */
       logic [63:0] i1,prod,sig1, sig2;
    float16  fout, f1, f2,si3; //f11,f22
    /* verilator lint_on UNUSEDSIGNAL */
    /* verilator lint_on UNDRIVEN */
    // logic[4:0] big_base, small_base, exp_adjust;
    assign f1= in1;
    assign f2  = in2;
    assign out = fout;
    // assign 
/* verilator lint_off PINMISSING */
    // float_conversion fc1(.f16_in(fout), .f8_out(out));
    // float_conversion fc2(.f8_in(in2), .f16_out(f2));
    /* verilator lint_on PINMISSING */
     
    // float_addition_16 add1(s1,  s2, si1);
    // float_addition_16 add2(si1, s3,  si2);
    // float_addition_16 add3(si2, s4,  si3);
    
    always_comb begin 
         fout=0;
        sig1=0;
        sig2=0;
        prod=0;
        exp_sum =0;
    // handle edge cases (maybe think if 0 works in every scenario)
        if(f1.exponent == 5'b11111 || f2.exponent== 5'b11111) begin
            fout.exponent = 5'b11111;
            //infinity case everything multiplied by infinity is infinity
            if (f1.exponent == 5'd15 && f1.mantissa == 0 || f2.exponent == 5'd5  && f2.mantissa==0) begin 
                fout.mantissa =0;
            end
            // nan case (everything multiplied by NaN is NaN)
            if(f1.exponent == 5'd15 && f1.mantissa != 0 || f2.exponent ==5'd15&& f2.mantissa!=0)begin 
                fout.mantissa =1;
            end
        end
        
        else if (f1.exponent==0 || f2.exponent==0) begin
            fout.mantissa=0;
            fout.exponent=0;
        end else  begin 
            

            sig1 = 64'({(f1.exponent != 0), f1.mantissa});
            sig2 = 64'({(f2.exponent != 0), f2.mantissa});
            prod = sig1 * sig2;
            exp_sum = 8'(f1.exponent) + 8'(f2.exponent) - 8'd15;

            if (prod[21]) begin 
                fout.mantissa = prod[20:11];
                exp_sum = exp_sum + 8'd1;
            end else begin
                fout.mantissa = prod[19:10];
            end
            fout.exponent = exp_sum[4:0];  // plus overflow/underflow checks
            fout.sign_bit = f1.sign_bit ^ f2.sign_bit;





                // i1 = f11.mantissa << (f11.exponent-f22.exponent);
                // i1 =   i1*f22.mantissa;


                // // find location of the first exponent
                // for(int i = 0; i <64;i++)begin 
                //     if(i1[i] ==1) begin 
                //         mid_exponent= i;
                //     end
                // end

                // s4.exponent = f22.exponent+ (mid_exponent -5'd10);

                // if (f22.exponent > s4.exponent)begin
                //      s4.mantissa = 10'(i1 >> ( s4.exponent-f22.exponent));
                // end else begin
                //      s4.exponent = 10'(i1 << (f22.exponent -s4.exponent));
                // end
            

            

        end
    end

endmodule


// module first_one(
// input logic [15:0] in;
// output logic[3:0] out;
// );
// always_comb begin 
//     out =0;
//     for(int i = 0; i <15;i++)begin 
//         if(in[i] ==1) begin 
//             out= i;
//         end
//     end
// end



// endmodule
