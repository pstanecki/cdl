
module float_addition_16
  import float_pkg::*;(
input logic[15:0] in1,
input logic[15:0] in2,
output logic[15:0] out
);
//NaaN cases
// localparam BIAS_16 =  15;


float16 f1, big_base, small_base;
float16 f2;
float16 fout;
// float8 fin1;
// float8 fin2;

assign f1 = in1;
assign f2 = in2;
/* verilator lint_off PINMISSING */
assign out = fout;
// float_conversion fc1(.f16_in(fout), .f8_out(out));
// float_conversion fc2(.f8_in(fin2), .f16_out(f2));
/* verilator lint_on PINMISSING */
// first_exp fe(mid_calculation_1[16:10], mid_exponent );

logic[31:0] s1, s2, s3;
/*verilator lint_off UNUSEDSIGNAL*/
logic[31:0] mid_exponent, mid_calculation_1, temp2, temp3, exp_mantissa;
/*verilator lint_on UNUSEDSIGNAL*/
// logic[31:0] mid_mantissa;
logic[4:0] first_exp;
// TODO: CHECK IF ADDITION IS OUT OF BOUNDS,, ACOUNT FOR IF ADDITION RESULTS IN INCREASE OF EXPONENT
always_comb begin
    first_exp =0;
    s1 =0;
    big_base =0;
    small_base =0;
    s2 =0;
    s3=0;
    fout=0;
    // handle edge cases (maybe think if 0 works in every scenario)
    if(f1.exponent == 5'b11111 || f2.exponent== 5'b11111) begin
        fout.exponent = 5'b11111;
        //infinity case everything multiplied by infinity is infinity
        if (f1.exponent == 5'd31 && f1.mantissa == 0 || f2.exponent == 5'd31  && f2.mantissa==0) begin 
            fout.mantissa =0;
        end
        // NaN case (everything multiplied by NaN is NaN)
        if(f1.exponent == 5'd31 && f1.mantissa != 0 || f2.exponent ==5'd31&& f2.mantissa!=0)begin 
            fout.mantissa =1;
        end

    end else if (f1.exponent==0 &&f2.exponent ==0) begin
        fout.mantissa=0;
        fout.exponent=0;
    end else begin 
      if(f1.exponent >f2.exponent)begin
        big_base = f1;
        small_base = f2;
      end else begin
        big_base = f2;
        small_base = f1;
      end

        s1 = 32'({21'b0,big_base.exponent !=0, big_base.mantissa }<< {27'b0,big_base.exponent-small_base.exponent});
        s2 = 32'({small_base.exponent!=0, small_base.mantissa});
        // put larger one into smaller one's basis
        
        if(big_base.sign_bit^small_base.sign_bit)begin
            s3 = s1-s2;
            if(big_base.sign_bit)begin 
                fout.sign_bit =1;
                
            end else begin 
                fout.sign_bit =0;
            end

        end  else begin 
            fout.sign_bit =1;
            s3 = 32'(s1+s2);
        end

        
        first_exp =0;
        // find the first instance of a 1
        for(int i =0; i < 32;i++)begin
            if(s3[i] ==1)begin 
                first_exp =i[4:0];
            end
        end

        fout.exponent = (first_exp-5'd10)+small_base.exponent ;
        if(fout.exponent > small_base.exponent)begin 
            // rounding
            // get the digit before getting cutoff
            
            fout.mantissa =10'(s3 >> (first_exp-5'd10)); 
            if(1'(s3 >> (first_exp-5'd10-1)))begin

                
                if ((~fout.mantissa) == 0)begin
                   fout.mantissa =0;
                   fout.exponent = fout.exponent +1;
                end else
                 fout.mantissa = fout.mantissa +1;
            end 
            
        end else begin
            fout.mantissa =10'(s3 <<(5'd10-first_exp)); 
        end

    end
end

endmodule
