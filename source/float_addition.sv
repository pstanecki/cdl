// typedef struct packed {
 
//     logic[9:0] mantissa;
//     logic[4:0] exponent;
//     logic sign_bit;

// }float16;
// typedef struct packed{
//     logic[2:0] mantissa;
//     logic[3:0] exponent;
//     logic sign_bit;

// }float8;

module float_addition 
  import float_pkg::*;(
input logic[7:0] in1,
input logic[7:0] in2,
output logic[7:0] out
);
//NaaN cases



float16 f1;
float16 f2;
float16 fout;
// float8 fin1;
// float8 fin2;

// assign fin1 = in1;
// assign fin2 = in2;
/* verilator lint_off PINMISSING */
float_conversion fc1(.f8_in(in1), .f16_out(f1), .f16_in(fout), .f8_out(out));
float_conversion fc2(.f8_in(in2), .f16_out(f2));
/* verilator lint_on PINMISSING */
// first_one fe(mid_calculation_1[16:10], mid_exponent );

logic[31:0] sum;
/*verilator lint_off UNUSEDSIGNAL*/
logic[31:0] mid_exponent, mid_calculation_1;
/*verilator lint_on UNUSEDSIGNAL*/
logic[31:0] mid_mantissa;
// TODO: CHECK IF ADDITION IS OUT OF BOUNDS,, ACOUNT FOR IF ADDITION RESULTS IN INCREASE OF EXPONENT
always_comb begin
    mid_mantissa = 0;
    mid_calculation_1 =0;
    mid_exponent =0;
    sum = 0;
    fout.mantissa =0;
    fout.exponent =0;
    fout.sign_bit=0;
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
                if(sum[10])begin 
                    fout.exponent = 1 + f1.exponent;
                    fout.mantissa  = fout.mantissa >>1;
                end else begin 
                    fout.exponent = f1.exponent;
                end 

            end else begin
                sum = ((32'(f1.mantissa) << {27'b0,f2.exponent -f1.exponent}) +32'(f2.exponent)) >> (f2.exponent -f1.exponent);
                sum = sum >> (f2.exponent - f1.exponent);
                if(sum[10])begin 
                    fout.exponent = 1 + f2.exponent;
                    fout.mantissa  = fout.mantissa >>1;
                end else begin 
                    fout.exponent = f2.exponent;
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
                    fout.exponent = fout.exponent -1;
                end
                if({22'b0,f2.mantissa} > mid_mantissa)begin 
                    fout.exponent = fout.exponent - 1;
                    // subtracted number 
                    mid_calculation_1  =  {22'(22'b1 << (fout.exponent - f2.exponent)),10'b0} - {22'b0,f2.mantissa }-mid_mantissa;
                    // mid_exponent
                    // when I carry it down the decimal system will look like this:
                    //  
                    // grab the first one
                    for(int i = 0; i <16;i++)begin 
                        // [16:10]
                        if(mid_calculation_1[i+10] ==1) begin 
                            mid_exponent= i;
                        end
                    end
                    fout.exponent = mid_exponent[4:0];
                    fout.mantissa = mid_calculation_1[9:0];
                end

                
                
                fout.sign_bit = f1.sign_bit;
            end
            else begin 
                
                sum = (32'(f2.mantissa) <<{27'b0,(f2.exponent-f1.exponent)}) - 32'(f1.mantissa);
                sum = sum >> (f2.exponent-f1.exponent);
                // check if mantissa is higher in lower exponent 
                mid_mantissa = 32'(f2.mantissa) << {27'b0, f2.exponent-f1.exponent};
                fout.exponent = f2.exponent;
                if(f1.exponent==f2.exponent) begin 
                    fout.exponent = fout.exponent -1;
                end
                if({22'b0,f1.mantissa} > mid_mantissa)begin 
                    fout.exponent = fout.exponent - 1;
                    // subtracted number 
                    mid_calculation_1  =  {22'(22'b1 << {17'b0,fout.exponent - f1.exponent}),10'b0} -(32'(f1.mantissa) -mid_mantissa);
                    // mid_exponent
                    // when I carry it down the decimal system will look like this:
                    // THIS IS WRONG
                    for(int i = 0; i <16;i++)begin 
                        if(mid_calculation_1[i+10] ==1) begin 
                            mid_exponent= i;
                        end
                    end

                    
                    fout.exponent = mid_exponent[4:0];
                    fout.mantissa = mid_calculation_1[9:0];
                end

                
                
                fout.sign_bit = f2.sign_bit;
            end

            // check where first 0 is to see how many exponents to go down

        end
        

    end
end

endmodule


// module first_one(
// input logic [15:0] in,
// output logic[3:0] out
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
