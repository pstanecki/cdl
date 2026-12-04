`timescale 1ns / 10ps

module systolic_integration #(
    parameter int ARRAY_LATENCY = 9
) (
    input logic clk,
    input logic n_rst,
    input logic hsel,
    input logic [9:0]  haddr,
    input logic [1:0]  htrans,
    input logic [1:0]  hsize,
    input logic hwrite,
    input logic [63:0] hwdata,
    output logic [63:0] hrdata,
    output logic hready,
    output logic hresp
);
    logic[ARRAY_LATENCY-1:0] valid_pipe;
    //ahb_subordinate
    logic start_inference, load_weights, clear_errors;
    logic [63:0] bias;
    logic [2:0]  activation_mode;
    logic write_weights, write_inputs, read_outputs;
    logic [63:0] write_data, read_data;
    logic transfer_done, transfer_failed;

    // controller
    logic busy, run_done, load_done;
    logic weight_fetch, array_load, array_input_valid;
    logic input_rearm, input_prime, input_pop;
    logic result_accept, result_gate;
    logic [63:0] array_data, array_bias;
    logic [1:0]  array_mode;
    logic [15:0] error_flags, error_flags_to_ahb;
    logic array_out_valid;
    logic [63:0] array_out_data;

 //data buffer
    logic host_weight_valid, host_weight_ready;
    logic host_input_valid,  host_input_ready;
    logic host_output_request, host_output_take, host_output_valid;
    logic [63:0] host_output_data;
    logic [3:0]  weight_count;
    logic [7:0]  input_count;
    logic mem_idle, weight_prefetched, input_prefetched, outputs_stored;
    logic output_buffer_ready;
    logic [63:0] weight_word, input_word;
    logic [7:0]  unread_count;
    logic [15:0] buffer_error_event;


  
    ahb_subordinate_acc u_ahb (
        
        .hburst (3'b000),            // bursts are bonus only
        
        .inference_done(run_done),          // one-cycle pulses, not sticky bits
        .weights_done(load_done),
        .buffer_occupancy_error (error_flags_to_ahb[0]),
        .overrun_error(error_flags_to_ahb[1]),
        .nan_result(error_flags_to_ahb[8]),
        .inf_result(error_flags_to_ahb[9]),
        .clk, .n_rst,
        .hsel, .haddr, .htrans, .hsize,
        .hwrite, .hwdata, .hrdata, .hready, .hresp,
        .busy,
        .start_inference, .load_weights,
        .bias, .activation_mode,
        .write_weights, .write_inputs, .read_outputs, .write_data,
        .transfer_done, .transfer_failed, .read_data,
       .clear_errors                                // NEW output port, see notes
    );

    // error flags timing issue preventio
    assign error_flags_to_ahb = error_flags & ~{16{clear_errors}};
  //  sram64 sram (
  //   .clk, .n_rst,
  //   .request_valid(req_valid), .request_write(req_write),
  //   .request_address(req_addr), .request_data(req_data),
  //   .request_ready(req_ready),
  //   .response_valid(resp_valid), .response_error(resp_error),
  //   .response_data(resp_data)
  // );
    systolic_controller u_ctrl (
        .clk, .n_rst,
        .cmd_load(load_weights),
        .cmd_start (start_inference),
        .weight_count, .input_count,
        .mem_idle, .weight_prefetched, .input_prefetched, .outputs_stored,
        .weight_word, .input_word,
        .output_buffer_ready,
        .array_out_valid, .array_out_data,
        .bias_data(bias),
        .activation_mode(activation_mode[1:0]),
        .error_event (buffer_error_event),
        .error_read_complete (clear_errors),
        .busy, .weight_fetch, .array_load, .load_done,
        .input_rearm, .input_prime, .array_input_valid, .input_pop,
        .result_gate, .result_accept, .run_done,
        .array_data, .array_bias, .array_mode,
        .inference_done(run_done),
        .weights_loaded (),
        .error_flags,
        .weight_last(),
        .input_last(),
        .outputs_seen ()
    );



       
    data_buffer u_buf (
        .clk, .n_rst,
        .host_weight_valid, .host_weight_data(write_data),
        .host_input_valid,  .host_input_data(write_data),
        .host_output_request, .host_output_take,
        .start_request(start_inference),
        .ctrl_busy(busy),
        .weight_fetch, .array_load, .load_done,
        .input_rearm, .input_prime, .input_pop,
        .result_accept, .run_done,
        .array_out_data,
        .host_input_ready, .host_output_valid, .host_output_data,
        .host_output_available(),
        .host_weight_ready,
        .weight_count, .input_count,
        .mem_idle, .weight_prefetched, .input_prefetched, .outputs_stored,
        .weight_word, .input_word,
        .output_buffer_ready,
        .unread_count,
        .start_ready(),
        .buffer_error_event
    );
    systolic_top_level sa(.clk,.n_rst,.load(array_load), .bias(array_bias), .activation_mode(activation_mode[1:0]),
     .inputs  (array_data),
        .outputs (array_out_data)
    );

    logic wr_accepted; 
    logic write_full, read_empty;
    logic read_ok;

    assign host_weight_valid = write_weights && !wr_accepted;
    assign host_input_valid = write_inputs  && !wr_accepted;
    assign host_output_request = read_outputs;

    // Error handling in case stalls
    assign write_full = (write_weights && (weight_count == 4'd8)) ||
                        (write_inputs  && (input_count  == 8'd128));
    assign read_empty = read_outputs && (unread_count == 8'd0) && !host_output_valid;

    assign read_ok  = read_outputs && host_output_valid;
    assign host_output_take = read_ok;             
    assign read_data = host_output_data;

    assign transfer_failed  = write_full || read_empty;
    assign transfer_done= wr_accepted || read_ok || transfer_failed;

    always_ff @(posedge clk, negedge n_rst) begin
        if (!n_rst)
            wr_accepted <= 1'b0;
        else if (wr_accepted)
            wr_accepted <= 1'b0;
        else if ((host_weight_valid && host_weight_ready) ||
                 (host_input_valid  && host_input_ready))
            wr_accepted <= 1'b1;
    end



    // Result valid = array_input_valid delayed by the array latency
    logic [ARRAY_LATENCY-1:0] valid;
    always_ff @(posedge clk, negedge n_rst) begin
        if (!n_rst)
            valid_pipe <= '0;
        else
            valid_pipe <= {valid_pipe[ARRAY_LATENCY-1:0], array_input_valid};
    end
    assign array_out_valid = valid_pipe[ARRAY_LATENCY-1];

endmodule


