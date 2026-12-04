
// module float_conversion
//   import float_pkg::*;
// (

//     input logic[7:0] f8_in,
//     output logic[15:0] f16_out,
//     input logic[15:0] f16_in,
//     output logic[7:0] f8_out
// );

// float8 f8; 
// assign f8 = f8_in;
// float16 f16; 
// assign f16 = f16_in;
// float8 f8o ;
// float16 f16o ;
// assign f8_out = f8o;
// assign f16_out = f16o;


// assign f8o.exponent = f16.exponent[3:0];
// assign f8o.mantissa = f16.mantissa[9:7];
// assign f8o.sign_bit = f16.sign_bit;

// assign  f16o.exponent =  {1'b0, f8.exponent};
// assign f16o.mantissa = f8.mantissa <<7;
// assign f16o.sign_bit= f8.sign_bit;

// endmodule

module float_conversion
  import float_pkg::*;
(
  input  logic [7:0]  f8_in,
  output logic [15:0] f16_out,
  input  logic [15:0] f16_in,
  output logic [7:0]  f8_out
);
  float8  f8,  f8o;
  float16 f16, f16o;
  logic signed [6:0] e;

  assign f8  = f8_in;
  assign f16 = f16_in;
  assign f16_out = f16o;
  assign f8_out  = f8o;

  // float8 -> float16

  // implement rounding
  always_comb begin
    f16o.sign_bit = f8.sign_bit;
    //nan
    if (f8.exponent == 4'hF) begin                 
      f16o.exponent = 5'd31;
      f16o.mantissa = {f8.mantissa, 7'b0};
    // zero (denormals flushed)
    end else if (f8.exponent == 4'h0) begin        
      f16o.exponent = 5'd0;
      f16o.mantissa = 10'd0;
    end else begin
      f16o.exponent = 5'(f8.exponent) + 5'd8;
      f16o.mantissa = {f8.mantissa, 7'b0};
    end
  end

  // float16 -> float8
  always_comb begin
    f8o.sign_bit = f16.sign_bit;
    e = 7'(f16.exponent) - 7'sd8;
    if (f16.exponent == 5'd31) begin               
      f8o.exponent = 4'hF;
      f8o.mantissa = (f16.mantissa != 0) ? 3'd1 : 3'd0;
    end else if (f16.exponent == 0 || e <= 0) begin 
      f8o.exponent = 4'd0;
      f8o.mantissa = 3'd0;
    end else if (e >= 15) begin                    
      f8o.exponent = 4'hF;
      f8o.mantissa = 3'd0;
    end else begin
      f8o.exponent = e[3:0];
      f8o.mantissa = f16.mantissa[9:7];
      // rounding
      if(f16.mantissa[6]) begin
        if(f8o.mantissa == 3'b111)begin
          f8o.exponent = f8o.exponent +1;
        end 
        f8o.mantissa = f8o.mantissa+1;
      end
    end
  end
endmodule
