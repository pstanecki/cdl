`timescale 1ns / 10ps

module tb_float_conversion;
  
  logic [7:0]  f8_in;  logic [15:0] f16_out;
  logic [15:0] f16_in; logic [7:0]  f8_out;
  float_conversion DUT (.*);
  initial begin
    f16_in = 16'h0; 
    for (int i = 0; i < 256; i++) begin
      f8_in = i[7:0]; #1;
      f16_in = f16_out; #1;       // round trip
      if (f8_out !== f8_in)
        $display("MISMATCH in=%h wide=%h back=%h", f8_in, f16_out, f8_out);
    end
    $finish;
  end
endmodule
