
module float_addition_16
  import float_pkg::*;(
input logic[15:0] in1,
input logic[15:0] in2,
output logic[15:0] out
);
//NaaN cases



float16 f1;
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
// first_one fe(mid_calculation_1[16:10], mid_exponent );

logic[31:0] sum;
/*verilator lint_off UNUSEDSIGNAL*/
logic[31:0] mid_exponent, mid_calculation_1, temp2, temp3, exp_mantissa;
/*verilator lint_on UNUSEDSIGNAL*/
logic[31:0] mid_mantissa;
logic[4:0] first_exp, shift, temp1;
// TODO: CHECK IF ADDITION IS OUT OF BOUNDS,, ACOUNT FOR IF ADDITION RESULTS IN INCREASE OF EXPONENT
always_comb begin
    mid_mantissa = 0;
    exp_mantissa=0;
    mid_calculation_1 =0;
    first_exp =0;
    mid_exponent =0;
    sum = 0;shift=0;
    first_exp =0;
    fout.mantissa =0;
    fout.exponent =0;
    fout.sign_bit=0;
    temp1=0;
    temp2=0;
    temp3=0;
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

    end
    
    else begin 
        sum = 0;

        // check if the sign bits are the same, then the sum is additive 
        if(f1.sign_bit ^f2.sign_bit ==0) begin
            if(f1.exponent > f2.exponent) begin
                // convert f1 to f2 basis
                sum = ((32'(f1.mantissa) << {27'b0,f1.exponent -f2.exponent})+32'(f2.mantissa));
                // convert back to f2 basis
                sum = sum >> (f1.exponent - f2.exponent);
                // sum[10] is a carry over bit
                // mantissa is 10 bits, so sum[10] is carry bit
                fout.mantissa  = sum[9:0];
                if(sum[10])begin 
                    fout.exponent = 1 + f1.exponent;
                    fout.mantissa  = fout.mantissa >>1;
                end else begin 
                    fout.exponent = f1.exponent;
                end 

            end else begin
                sum = ((32'(f1.mantissa) << {27'b0,f2.exponent -f1.exponent}) +32'(f2.mantissa)) ;
                sum = sum >> (f2.exponent - f1.exponent);
                fout.mantissa  = sum[9:0];
                if(sum[10])begin 
                    fout.exponent = 1 + f2.exponent;
                    fout.mantissa  = fout.mantissa >>1;
                end else begin 
                    fout.exponent = f2.exponent;
                end 
                if(f1.exponent == f2.exponent)begin 
                    fout.exponent = fout.exponent +1;
                    fout.mantissa  = fout.mantissa >>1;
                end
            end
            // check if negative    

            fout.sign_bit = f1.sign_bit &f2.sign_bit;
        // if conflicting signs 
        end else begin 
            //if f1 is greater than f2
            
            if(f1.exponent > f2.exponent || f2.exponent ==f1.exponent && f1.mantissa > f2.mantissa) begin 
                sum = ((32'(f1.mantissa) << {27'b0,f1.exponent-f2.exponent}) - 32'(f2.mantissa));
                sum = sum >> (f1.exponent-f2.exponent);
                // check if mantissa is higher in lower exponent 
                mid_mantissa = 32'(f1.mantissa)<< {27'b0, f1.exponent-f2.exponent};
                fout.exponent = f1.exponent;
                if(f1.exponent==f2.exponent) begin 
                    // sort of a shortcut but works i think
                    // 2^n + (frac_1)*2^n-2^n-(frac_2)*2^n
                    // (frac_1)*2^n-(frac_2)*2^n = 
                    temp1 = fout.exponent -1;
                    mid_mantissa = (mid_mantissa - 32'(f2.mantissa)) << 1;

                    // find the first one in the mantissa
                    for(int i = 0; i <11;i++)begin 
                        if(mid_mantissa[i] ==1) begin 
                            first_exp= i[4:0];
                        end
                    end
                    shift =temp1 -(5'd10-first_exp[4:0]);
                    if((5'd10-first_exp[4:0]) > temp1 ) begin
                         
                         mid_mantissa = {22'b0,10'(mid_mantissa[9:0] << temp1)};
                         fout.exponent = 0;
                         fout.mantissa = mid_mantissa[9:0];
                    end
                    else begin
                        fout.exponent = fout.exponent -shift-1;
                        mid_mantissa = {22'b0,10'(mid_mantissa[9:0] << shift)};
                        fout.mantissa = mid_mantissa[9:0];
                    end
                end else begin
                if({22'b0,f2.mantissa} > mid_mantissa)begin 
                    // subtract raw mantissa
                    fout.exponent = fout.exponent - 1;
                    // subtracted number 
                    // example 2.1-1.9
                    // because 2,1, 1^0 0{10}, - the difference in mantissa in their respective basis

                    // respect  to smallest basis
                    mid_calculation_1  =  {22'(22'b1 << {17'b0,fout.exponent - f2.exponent}),10'b0} 
                                         -((32'(f2.mantissa) -mid_mantissa) );
                    // calculation in 
                    

                    // mid_exponent
                    // when I carry it down the decimal system will look like this:
                    // THIS IS WRONG
                    for(int i = 0; i <32;i++)begin 
                        if(mid_calculation_1[i] ==1) begin 
                            mid_exponent= i;
                        end
                    end

                    // right now it's centered around hte lower exponent, 
                    // if the mantissa equals the lower exponent, then just grab lower 10 bits, otherwise, shift around
                    fout.exponent = f2.exponent + (mid_exponent[4:0]- 5'd10);
                    
                    fout.mantissa = 10'(mid_calculation_1 >> (fout.exponent -f2.exponent));
                end else begin 
                     // the larger number's mantissa is larger
                    // fout.exponent = mid_exponent[4:0];
                    // mid_mantissa = mid_mantissa -32'(f1.mantissa);
                    exp_mantissa  = 32'b1_00000_00000  ; //curently in the f2 basis
                    // 32'd_s10000_00000 << (f1.exponent-f2.exponent-1) is the base adjusted lower exponent's contribution to the mantissa
                    if (mid_mantissa >= exp_mantissa) begin 
                        // the highest exponent stays the same because it doesn't bring it down a place
                        fout.mantissa = 10'((mid_mantissa-exp_mantissa) >> (f1.exponent-f2.exponent)); //convert back to higher-order basis
                    end else begin 
                        
                        fout.mantissa=10'((32'b1_00000_00000 << (f1.exponent-f2.exponent-1)) -(exp_mantissa-mid_mantissa)) >>(f1.exponent-f2.exponent); //10'(((32'b1_00000_00000 << (f2.exponent-f1.exponent)) - (exp_mantissa-mid_mantissa) )>>(f1.exponent-f2.exponent)); //remainder
                        fout.exponent = fout.exponent -1;
                      end
 
                end
                end

                
                
                fout.sign_bit = f1.sign_bit;
            end
            else begin 
                // f2 is greater than f1
                // sum = (32'(f2.mantissa) <<{27'b0,(f2.exponent-f1.exponent)}) - 32'(f1.mantissa);
                // sum = sum >> (f2.exponent-f1.exponent);
                // check if mantissa is higher in lower exponent 

                // convert to f1 basis
                mid_mantissa = 32'(f2.mantissa) << {27'b0, f2.exponent-f1.exponent};
                // BIG PROBLEM
                fout.exponent = f2.exponent;
                if(f1.exponent==f2.exponent) begin  //DONE
                    // sort of a shortcut but works i think
                    // 2^n + (frac_1)*2^n-2^n-(frac_2)*2^n
                    // (frac_1)*2^n-(frac_2)*2^n = 
                    temp1 = fout.exponent -1;
                    // now we're using mid_mantissa as a sum, so subtracting f2 mantissa from f1.mantissa, shift by 1
                    mid_mantissa = (mid_mantissa - 32'(f1.mantissa)) << 1;

                    // find the first '1'  in the mantissa
                    for(int i = 0; i <11;i++)begin 
                        if(mid_mantissa[i] ==1) begin 
                            first_exp= i[4:0];
                        end
                    end
                    shift =temp1-(5'd10-first_exp[4:0]);
                    if((5'd10-first_exp[4:0]) > temp1 ) begin
                         mid_mantissa = {22'b0,10'(mid_mantissa[9:0] << temp1)};
                         fout.exponent = 0;
                    end
                    else begin
                        fout.exponent = fout.exponent -shift-1;
                        mid_mantissa = {22'b0,10'(mid_mantissa[9:0] << shift)};
                       
                    end
                     fout.mantissa = mid_mantissa[9:0];
                end else begin
                if({22'b0,f1.mantissa} > mid_mantissa)begin 
                    // subtract raw mantissa
                    fout.exponent = fout.exponent - 1;
                    // subtracted number 
                    // example 2.1-1.9
                    // because 2,1, 1^0 0{10}, - the difference in mantissa in their respective basis

                    // respect  to smallest basis
                    mid_calculation_1  =  {22'(22'b1 << {17'b0,fout.exponent - f1.exponent}),10'b0} 
                                         -((32'(f1.mantissa) -mid_mantissa) );
                    // calculation in 
                    

                    // mid_exponent
                    // when I carry it down the decimal system will look like this:
                    // THIS IS WRONG
                    for(int i = 0; i <32;i++)begin 
                        if(mid_calculation_1[i] ==1) begin 
                            mid_exponent= i;
                        end
                    end

                    // right now it's centered around hte lower exponent, 
                    // if the mantissa equals the lower exponent, then just grab lower 10 bits, otherwise, shift around
                    fout.exponent = f1.exponent + (mid_exponent[4:0]- 5'd10);
                    if(fout.exponent > f1.exponent)
                       fout.mantissa = 10'(mid_calculation_1 >> (fout.exponent -f1.exponent));
                    else
                       fout.mantissa = 10'(mid_calculation_1 << (f1.exponent -fout.exponent));
                    
                    // fout.mantissa = mid_calculation_1
                end else begin   //DONE
                    // the larger number's mantissa is larger
                    // fout.exponent = mid_exponent[4:0];
                    // mid_mantissa = mid_mantissa -32'(f1.mantissa);
                    exp_mantissa  = 32'b1_00000_00000  ; //curently in the f2 basis
                    // 32'd_s10000_00000 << (f1.exponent-f2.exponent-1) is the base adjusted lower exponent's contribution to the mantissa
                    if (mid_mantissa >= exp_mantissa) begin 
                        // the highest exponent stays the same because it doesn't bring it down a place
                        fout.mantissa = 10'((mid_mantissa-exp_mantissa) >> (f2.exponent-f1.exponent)); //convert back to higher-order basis
                    end else begin 
                        
                        fout.mantissa=10'((32'b1_00000_00000 << (f2.exponent-f1.exponent-1)) -(exp_mantissa-mid_mantissa)) >>(f2.exponent-f1.exponent); //10'(((32'b1_00000_00000 << (f2.exponent-f1.exponent)) - (exp_mantissa-mid_mantissa) )>>(f1.exponent-f2.exponent)); //remainder
                        fout.exponent = fout.exponent -1;
                      end
                end
                end
                fout.sign_bit = f2.sign_bit;
            end

            // check where first 0 is to see how many exponents to go down

        end
        

    end
end

endmodule
