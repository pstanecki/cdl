`timescale 1ns / 10ps

module data_buffer (
    input logic clk, n_rst,
    input logic host_weight_valid,
    input logic [63:0] host_weight_data,
    input logic host_input_valid,
    input logic [63:0] host_input_data,
    input logic host_output_request, host_output_take,
    input logic start_request, ctrl_busy,
    input logic weight_fetch, array_load, load_done,
    input logic input_rearm, input_prime, input_pop,
    input logic result_accept, run_done,
    input logic [63:0] array_out_data,
    output logic host_input_ready,
    output logic host_output_valid,
    output logic [63:0] host_output_data,
    output logic host_output_available,
    output logic host_weight_ready,
    output logic [3:0] weight_count,
    output logic [7:0] input_count,
    output logic mem_idle, weight_prefetched, input_prefetched,
    output logic outputs_stored,
    output logic [63:0] weight_word, input_word,
    output logic output_buffer_ready,
    output logic [7:0] unread_count,
    output logic start_ready,
    output logic [15:0] buffer_error_event
);

    localparam BANKS = 16;
    localparam FIFO_DEPTH = 8;

    // weight sram
    logic weight_request_valid, weight_request_write, weight_request_ready;
    logic [9:0] weight_request_address;
    logic [63:0] weight_request_data, weight_response_data;
    logic weight_response_valid, weight_response_error;
    logic weight_write_pending, weight_read_pending, weight_write_retry;
    logic weight_write_issue, weight_read_issue, weight_retry_issue;
    logic [9:0] weight_retry_address;
    logic [63:0] weight_retry_data;
    logic [3:0] weight_committed, weight_read_index, weight_stream_index;
    logic [63:0] weight_cache [0:7];

    // input sram
    logic [BANKS-1:0] input_request_valid, input_request_write;
    logic [BANKS-1:0] input_request_ready;
    logic [BANKS-1:0] input_response_valid, input_response_error;
    logic [9:0] input_request_address [0:BANKS-1];
    logic [63:0] input_request_data [0:BANKS-1];
    logic [63:0] input_response_data [0:BANKS-1];
    logic [BANKS-1:0] input_write_pending, input_read_pending;
    logic [BANKS-1:0] input_write_retry;
    logic [BANKS-1:0] input_read_issue, input_write_issue, input_retry_issue;
    logic [9:0] input_retry_address [0:BANKS-1];
    logic [63:0] input_retry_data [0:BANKS-1];
    logic [BANKS-1:0] input_cache_valid;
    logic [63:0] input_cache [0:BANKS-1];
    logic [7:0] input_read_index [0:BANKS-1];
    logic [7:0] input_committed, run_target, input_next_order;
    logic input_active;
    logic [63:0] input_fifo [0:FIFO_DEPTH-1];
    logic [2:0] input_write_ptr, input_read_ptr;
    logic [3:0] input_fifo_count;
    logic input_fifo_push, input_fifo_pop;
    logic [3:0] prefetch_target;

    // output sram
    logic [BANKS-1:0] output_request_valid, output_request_write;
    logic [BANKS-1:0] output_request_ready;
    logic [BANKS-1:0] output_response_valid, output_response_error;
    logic [9:0] output_request_address [0:BANKS-1];
    logic [63:0] output_request_data [0:BANKS-1];
    logic [63:0] output_response_data [0:BANKS-1];
    logic [BANKS-1:0] output_write_pending, output_read_pending;
    logic [BANKS-1:0] output_write_retry;
    logic [BANKS-1:0] output_write_issue, output_read_issue, output_retry_issue;
    logic [9:0] output_retry_address [0:BANKS-1];
    logic [63:0] output_retry_data [0:BANKS-1];
    logic [63:0] output_fifo [0:FIFO_DEPTH-1];
    logic [2:0] output_write_ptr, output_read_ptr;
    logic [3:0] output_fifo_count;
    logic [7:0] output_accepted, output_issued, output_committed;
    logic [7:0] host_read_index;
    logic output_fifo_push, output_fifo_pop, output_host_pending;
    logic host_output_waiting;
    logic [3:0] input_write_bank, output_issue_bank, output_host_bank;
    logic weight_host_accept, input_host_accept, output_host_accept;
    logic any_sram_error, run_rearm_accept;
    logic [4:0] input_commit_delta, output_commit_delta;

    // host requests
    assign input_write_bank = input_count[3:0];
    assign output_issue_bank = output_issued[3:0];
    assign output_host_bank = host_read_index[3:0];
    assign host_weight_ready = !ctrl_busy && (weight_count < 4'd8) && !weight_write_pending && !weight_read_pending && weight_request_ready;
    assign host_input_ready = !ctrl_busy && (input_count < 8'd128) && !input_write_pending[input_write_bank] && !input_read_pending[input_write_bank] && input_request_ready[input_write_bank];
    assign weight_host_accept = host_weight_valid && host_weight_ready;
    assign input_host_accept = host_input_valid && host_input_ready;

    // weight requests
    assign weight_write_issue = weight_host_accept;
    assign weight_read_issue = weight_fetch && (weight_read_index < 4'd8) && !weight_read_pending && !weight_write_pending && weight_request_ready;
    assign weight_retry_issue = weight_write_pending && weight_write_retry && weight_request_ready;
    assign weight_request_valid = weight_retry_issue || weight_write_issue || weight_read_issue;
    assign weight_request_write = weight_retry_issue || weight_write_issue;
    assign weight_request_address = weight_retry_issue ? weight_retry_address : (weight_write_issue ? {6'd0, weight_count} : {6'd0, weight_read_index});
    assign weight_request_data = weight_retry_issue ? weight_retry_data : host_weight_data;

    sram64 WEIGHT_BANK (
        .clk(clk),
        .n_rst(n_rst),
        .request_valid(weight_request_valid),
        .request_write(weight_request_write),
        .request_address(weight_request_address),
        .request_data(weight_request_data),
        .request_ready(weight_request_ready),
        .response_valid(weight_response_valid),
        .response_error(weight_response_error),
        .response_data(weight_response_data)
    );

    // input and output banks
    genvar bank;
    generate
        for (bank = 0; bank < BANKS; bank++) begin : SRAM_BANKS

            assign input_write_issue[bank] = input_host_accept && (input_write_bank == bank);
            assign input_read_issue[bank] = input_active && input_prime && !input_write_pending[bank] && !input_read_pending[bank] && !input_cache_valid[bank] && (input_read_index[bank] < run_target) && input_request_ready[bank] && !input_write_issue[bank];
            assign input_retry_issue[bank] = input_write_pending[bank] && input_write_retry[bank] && input_request_ready[bank];
            assign input_request_valid[bank] = input_retry_issue[bank] || input_write_issue[bank] || input_read_issue[bank];
            assign input_request_write[bank] = input_retry_issue[bank] || input_write_issue[bank];
            assign input_request_address[bank] = input_retry_issue[bank] ? input_retry_address[bank] : (input_write_issue[bank] ? {6'd0, input_count[7:4]} : {6'd0, input_read_index[bank][7:4]});
            assign input_request_data[bank] = input_retry_issue[bank] ? input_retry_data[bank] : host_input_data;

            sram64 INPUT_BANK (
                .clk(clk),
                .n_rst(n_rst),
                .request_valid(input_request_valid[bank]),
                .request_write(input_request_write[bank]),
                .request_address(input_request_address[bank]),
                .request_data(input_request_data[bank]),
                .request_ready(input_request_ready[bank]),
                .response_valid(input_response_valid[bank]),
                .response_error(input_response_error[bank]),
                .response_data(input_response_data[bank])
            );

            assign output_retry_issue[bank] = output_write_pending[bank] && output_write_retry[bank] && output_request_ready[bank];
            assign output_write_issue[bank] = (output_fifo_count != 0) && (output_issued < output_accepted) && (output_issue_bank == bank) && !output_write_pending[bank] && output_request_ready[bank];
            assign output_read_issue[bank] = !ctrl_busy && (host_output_request || host_output_waiting) && !host_output_valid && !output_host_pending && (host_read_index < output_committed) && (output_host_bank == bank) && !output_write_pending[bank] && !output_write_issue[bank] && output_request_ready[bank];
            assign output_request_valid[bank] = output_retry_issue[bank] || output_write_issue[bank] || output_read_issue[bank];
            assign output_request_write[bank] = output_retry_issue[bank] || output_write_issue[bank];
            assign output_request_address[bank] = output_retry_issue[bank] ? output_retry_address[bank] : (output_write_issue[bank] ? {6'd0, output_issued[7:4]} : {6'd0, host_read_index[7:4]});
            assign output_request_data[bank] = output_retry_issue[bank] ? output_retry_data[bank] :  output_fifo[output_read_ptr];

            sram64 OUTPUT_BANK (
                .clk(clk),
                .n_rst(n_rst),
                .request_valid(output_request_valid[bank]),
                .request_write(output_request_write[bank]),
                .request_address(output_request_address[bank]),
                .request_data(output_request_data[bank]),
                .request_ready(output_request_ready[bank]),
                .response_valid(output_response_valid[bank]),
                .response_error(output_response_error[bank]),
                .response_data(output_response_data[bank])
            );
        end
    endgenerate

    // fifo controls
    assign input_fifo_pop = input_pop && (input_fifo_count != 0);
    assign input_fifo_push = input_active && input_prime && (input_next_order < run_target) && input_cache_valid[input_next_order[3:0]] && ((input_fifo_count < FIFO_DEPTH) || input_fifo_pop);
    assign input_word = (input_fifo_count != 0) ? input_fifo[input_read_ptr] : 64'd0;
    assign prefetch_target = (run_target < 8'd8) ? {1'b0, run_target[2:0]} : 4'd8;
    assign input_prefetched = input_active && input_prime && (prefetch_target != 0) && (input_fifo_count >= prefetch_target);
    assign output_fifo_pop = |output_write_issue;
    assign output_buffer_ready = (output_accepted < run_target) && ((output_fifo_count < FIFO_DEPTH) || output_fifo_pop);
    assign output_fifo_push = result_accept && output_buffer_ready;
    assign output_host_accept = |output_read_issue;

    // status
    assign weight_prefetched = (weight_read_index == 4'd8) && !weight_read_pending;
    assign weight_word = (weight_stream_index < 4'd8) ? weight_cache[weight_stream_index[2:0]] : 64'd0;
    assign mem_idle = (weight_count == weight_committed) && (input_count == input_committed) && !weight_write_pending && !weight_read_pending && !(|input_write_pending) && !(|input_read_pending) && !(|output_write_pending) && !(|output_read_pending) && !output_host_pending;
    assign outputs_stored = (run_target != 0) && (output_accepted == run_target) && (output_issued == run_target) && (output_committed == run_target) && (output_fifo_count == 0) && !(|output_write_pending);
    assign unread_count = (output_committed >= host_read_index) ? (output_committed - host_read_index) : 8'd0;
    assign host_output_available = (unread_count != 0) && !ctrl_busy;
    assign start_ready = (unread_count == 0) && (output_accepted == output_committed) && (output_fifo_count == 0) && !(|output_write_pending) && !host_output_valid && !output_host_pending && !host_output_waiting;
    assign run_rearm_accept = input_rearm && start_ready && mem_idle;

    // response counting
    always_comb begin
        input_commit_delta = 0;
        output_commit_delta = 0;

        for (int i = 0; i < BANKS; i++) begin
            if (input_response_valid[i] && input_write_pending[i] &&
                !input_response_error[i]) begin
                input_commit_delta = input_commit_delta + 5'd1;
            end

            if (output_response_valid[i] && output_write_pending[i] &&
                !output_response_error[i]) begin
                output_commit_delta = output_commit_delta + 5'd1;
            end
        end
    end

    // error events
    always_comb begin
        any_sram_error = weight_response_valid && weight_response_error;

        for (int i = 0; i < BANKS; i++) begin
            if (input_response_valid[i] && input_response_error[i]) begin
                any_sram_error = 1'b1;
            end

            if (output_response_valid[i] && output_response_error[i]) begin
                any_sram_error = 1'b1;
            end
        end

        buffer_error_event = 16'd0;

        if (any_sram_error || (host_weight_valid && !ctrl_busy && (weight_count == 4'd8)) || (host_input_valid && !ctrl_busy && (input_count == 8'd128)) || (input_pop && !input_fifo_pop) || (result_accept && !output_buffer_ready)) begin
            buffer_error_event[0] = 1'b1;
        end

        if ((start_request && !start_ready) || (input_rearm && !run_rearm_accept)) begin
            buffer_error_event[1] = 1'b1;
        end

        if (ctrl_busy && (host_weight_valid || host_input_valid || host_output_request)) begin
            buffer_error_event[3] = 1'b1;
        end
    end

    // weight pointers and cache
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            weight_count <= 0;
            weight_committed <= 0;
            weight_read_index <= 0;
            weight_stream_index <= 0;
            weight_write_pending <= 0;
            weight_write_retry <= 0;
            weight_retry_address <= 0;
            weight_retry_data <= 0;
            weight_read_pending <= 0;

            // reset weight cache
            for (int i = 0; i < 8; i++) begin
                weight_cache[i] <= 64'd0;
            end
        end
        else begin
            if (weight_write_issue) begin
                weight_count <= weight_count + 4'd1;
                weight_write_pending <= 1'b1;
                weight_retry_address <= weight_request_address;
                weight_retry_data <= weight_request_data;
            end

            if (weight_retry_issue) begin
                weight_write_retry <= 1'b0;
            end

            if (weight_read_issue) begin
                weight_read_pending <= 1'b1;
            end

            if (weight_response_valid) begin
                if (weight_write_pending) begin
                    if (weight_response_error) begin
                        weight_write_retry <= 1'b1;
                    end
                    else begin
                        weight_write_pending <= 1'b0;
                        weight_write_retry <= 1'b0;
                        weight_committed <= weight_committed + 4'd1;
                    end
                end
                else if (weight_read_pending) begin
                    weight_read_pending <= 1'b0;

                    if (!weight_response_error) begin
                        weight_cache[weight_read_index[2:0]] <= weight_response_data;
                        weight_read_index <= weight_read_index + 4'd1;
                    end
                end
            end

            if (array_load) begin
                weight_stream_index <= weight_stream_index + 4'd1;
            end

            if (load_done) begin
                weight_count <= 0;
                weight_committed <= 0;
                weight_read_index <= 0;
                weight_stream_index <= 0;
                weight_write_retry <= 0;
            end
        end
    end

    // input write pointers
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            input_count <= 0;
            input_committed <= 0;
        end
        else begin
            if (input_host_accept) begin
                input_count <= input_count + 8'd1;
            end

            if (input_commit_delta != 0) begin
                input_committed <= input_committed + {3'd0, input_commit_delta};
            end

            if (run_done) begin
                input_count <= 0;
                input_committed <= 0;
            end
        end
    end

    // input prefetch and fifo
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            run_target <= 0;
            input_active <= 0;
            input_next_order <= 0;
            input_fifo_count <= 0;
            input_write_ptr <= 0;
            input_read_ptr <= 0;
            input_write_pending <= 0;
            input_write_retry <= 0;
            input_read_pending <= 0;
            input_cache_valid <= 0;

            // reset input cache
            for (int i = 0; i < BANKS; i++) begin
                input_cache[i] <= 64'd0;
            end

            // reset input fifo
            for (int i = 0; i < FIFO_DEPTH; i++) begin
                input_fifo[i] <= 64'd0;
            end

            for (int i = 0; i < BANKS; i++) begin
                input_retry_address[i] <= 0;
                input_retry_data[i] <= 0;
            end

            for (int i = 0; i < BANKS; i++) begin
                input_read_index[i] <= 8'(i);
            end
        end
        else begin
            if (run_rearm_accept) begin
                run_target <= input_count;
                input_active <= 1'b1;
                input_next_order <= 0;
                input_fifo_count <= 0;
                input_write_ptr <= 0;
                input_read_ptr <= 0;
                input_cache_valid <= 0;
                input_read_pending <= 0;

                for (int i = 0; i < BANKS; i++) begin
                    input_read_index[i] <= 8'(i);
                end
            end
            else begin
                if (input_fifo_push) begin
                    input_fifo[input_write_ptr] <= input_cache[input_next_order[3:0]];
                    input_write_ptr <= input_write_ptr + 3'd1;
                    input_cache_valid[input_next_order[3:0]] <= 1'b0;
                    input_read_index[input_next_order[3:0]] <= input_read_index[input_next_order[3:0]] + 8'd16;
                    input_next_order <= input_next_order + 8'd1;
                end

                if (input_fifo_pop) begin
                    input_read_ptr <= input_read_ptr + 3'd1;
                end

                case ({input_fifo_push, input_fifo_pop})
                    2'b10: begin
                        input_fifo_count <= input_fifo_count + 4'd1;
                    end

                    2'b01: begin
                        input_fifo_count <= input_fifo_count - 4'd1;
                    end

                    default: begin
                        input_fifo_count <= input_fifo_count;
                    end
                endcase

                for (int i = 0; i < BANKS; i++) begin
                    if (input_read_issue[i]) begin
                        input_read_pending[i] <= 1'b1;
                    end

                    if (input_response_valid[i] && input_read_pending[i]) begin
                        input_read_pending[i] <= 1'b0;

                        if (!input_response_error[i]) begin
                            input_cache[i] <= input_response_data[i];
                            input_cache_valid[i] <= 1'b1;
                        end
                    end
                end
            end

            for (int i = 0; i < BANKS; i++) begin
                if (input_write_issue[i]) begin
                    input_write_pending[i] <= 1'b1;
                    input_retry_address[i] <= input_request_address[i];
                    input_retry_data[i] <= input_request_data[i];
                end

                if (input_retry_issue[i]) begin
                    input_write_retry[i] <= 1'b0;
                end

                if (input_response_valid[i] && input_write_pending[i]) begin
                    if (input_response_error[i]) begin
                        input_write_retry[i] <= 1'b1;
                    end
                    else begin
                        input_write_pending[i] <= 1'b0;
                        input_write_retry[i] <= 1'b0;
                    end
                end
            end

            if (run_done) begin
                input_active <= 1'b0;
                input_cache_valid <= 0;
            end
        end
    end

    // output queue and commits
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            output_write_ptr <= 0;
            output_read_ptr <= 0;
            output_fifo_count <= 0;
            output_accepted <= 0;
            output_issued <= 0;
            output_committed <= 0;
            output_write_pending <= 0;
            output_write_retry <= 0;

            // reset output fifo
        for (int i = 0; i < FIFO_DEPTH; i++) begin
            output_fifo[i] <= 64'd0;
        end

            for (int i = 0; i < BANKS; i++) begin
                output_retry_address[i] <= 0;
                output_retry_data[i] <= 0;
            end
        end
        else begin
            if (run_rearm_accept) begin
                output_write_ptr <= 0;
                output_read_ptr <= 0;
                output_fifo_count <= 0;
                output_accepted <= 0;
                output_issued <= 0;
                output_committed <= 0;
                output_write_pending <= 0;
                output_write_retry <= 0;
            end
            else begin
                if (output_fifo_push) begin
                    output_fifo[output_write_ptr] <= array_out_data;
                    output_write_ptr <= output_write_ptr + 3'd1;
                    output_accepted <= output_accepted + 8'd1;
                end

                if (output_fifo_pop) begin
                    output_read_ptr <= output_read_ptr + 3'd1;
                    output_issued <= output_issued + 8'd1;
                end

                case ({output_fifo_push, output_fifo_pop})
                    2'b10: begin
                        output_fifo_count <= output_fifo_count + 4'd1;
                    end

                    2'b01: begin
                        output_fifo_count <= output_fifo_count - 4'd1;
                    end

                    default: begin
                        output_fifo_count <= output_fifo_count;
                    end
                endcase

                if (output_commit_delta != 0) begin
                    output_committed <= output_committed + {3'd0, output_commit_delta};
                end

                for (int i = 0; i < BANKS; i++) begin
                    if (output_write_issue[i]) begin
                        output_write_pending[i] <= 1'b1;
                        output_retry_address[i] <= output_request_address[i];
                        output_retry_data[i] <= output_request_data[i];
                    end

                    if (output_retry_issue[i]) begin
                        output_write_retry[i] <= 1'b0;
                    end

                    if (output_response_valid[i] && output_write_pending[i]) begin
                        if (output_response_error[i]) begin
                            output_write_retry[i] <= 1'b1;
                        end
                        else begin
                            output_write_pending[i] <= 1'b0;
                            output_write_retry[i] <= 1'b0;
                        end
                    end
                end
            end
        end
    end

    // output readback
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            host_read_index <= 0;
            host_output_data <= 0;
            host_output_valid <= 0;
            output_host_pending <= 0;
            host_output_waiting <= 0;
            output_read_pending <= 0;
        end
        else begin
            if (run_rearm_accept) begin
                host_read_index <= 0;
                host_output_valid <= 0;
                output_host_pending <= 0;
                host_output_waiting <= 0;
                output_read_pending <= 0;
            end
            else begin
                if (host_output_request && !ctrl_busy &&
                    (host_read_index < output_committed) &&
                    !host_output_valid && !output_host_pending) begin
                    host_output_waiting <= 1'b1;
                end

                if (output_host_accept) begin
                    output_host_pending <= 1'b1;
                    host_output_waiting <= 1'b0;
                end

                for (int i = 0; i < BANKS; i++) begin
                    if (output_read_issue[i]) begin
                        output_read_pending[i] <= 1'b1;
                    end

                    if (output_response_valid[i] && output_read_pending[i]) begin
                        output_read_pending[i] <= 1'b0;
                        output_host_pending <= 1'b0;

                        if (output_response_error[i]) begin
                            host_output_waiting <= 1'b1;
                        end
                        else begin
                            host_output_data <= output_response_data[i];
                            host_output_valid <= 1'b1;
                        end
                    end
                end

                if (host_output_valid && host_output_take) begin
                    host_output_valid <= 1'b0;
                    host_read_index <= host_read_index + 8'd1;
                end
            end
        end
    end

endmodule


