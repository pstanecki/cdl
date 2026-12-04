`timescale 1ns / 10ps

// // includse the registers;



module systolic_array (
  input logic clk, n_rst, load,
  input logic [63:0] inputs,
  output logic [63:0] outputs
);
  logic [7:0] weights[8][8];
  // logic [7:0] x_in[8];// column 0 inputs
  // logic [7:0] x_pass[8][9];// horizontal: x_pass[r][c] feeds column c
  wire logic [7:0] x_pass [0:7][0:8];
  logic [7:0] sum[9][8];// vertical: sum[r][c] feeds row r

  // weight shift-in
  always_ff @(posedge clk, negedge n_rst) begin
    if (!n_rst) begin
      for (int i = 0; i < 8; i++) begin
            for (int j = 0; j < 8; j++) begin
                weights[i][j] <= '0;
            end
      end

    end else if (load) begin
      for (int i = 0; i < 8; i++) begin
          for (int j = 0; j < 8; j++) begin 
             weights[i][j] <= weights[i][j+1];
            
          end
           weights[i][0] <= inputs[i*8 +: 8];
        end
    end
  end
  generate 
    
    for (genvar r = 0; r < 8; r++) begin : g_input
        assign x_pass[r][0] = load ? 8'h00 : inputs[r*8 +: 8];
    end

    
  endgenerate 
  generate
  for (genvar c = 0; c < 8; c++) begin : g_col
        assign sum[0][c] = 8'h00;
        for (genvar r = 0; r < 8; r++) begin : g_row
        perceptron pe (  .clk, .n_rst, .x(x_pass[r][c]), .x_out(x_pass[r][c+1]), .previous_sum(sum[r][c]), 
            .out(sum[r+1][c]), .weight(weights[r][c]), .load(load)
        );
        end
        assign outputs[c*8 +: 8] = sum[8][c];
    end
  endgenerate
endmodule
