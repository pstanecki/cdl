`timescale 1ns / 10ps

module systolic_controller (
    
    input logic clk, n_rst,
    input logic cmd_load, cmd_start,
    input logic [3:0] weight_count,
    input logic [7:0] input_count,
    input logic mem_idle, weight_prefetched, input_prefetched, outputs_stored,
    input logic [63:0] weight_word, input_word,
    input logic output_buffer_ready,
    input logic array_out_valid,
    input logic [63:0] array_out_data,
    input logic [63:0] bias_data,
    input logic [1:0] activation_mode,
    input logic [15:0] error_event,
    input logic error_read_complete,

    output logic busy, weight_fetch, array_load, load_done,
    output logic input_rearm, input_prime, array_input_valid, input_pop,
    output logic result_gate, result_accept, run_done,
    output logic [63:0] array_data, array_bias,
    output logic [1:0] array_mode,
    output logic inference_done, weights_loaded,
    output logic [15:0] error_flags,
    output logic weight_last, input_last, outputs_seen
);

    typedef enum logic [3:0] {
        IDLE,
        W_WAIT,
        W_PREFETCH,
        W_STREAM,
        W_DONE,
        I_WAIT,
        I_LAUNCH,
        I_PREFETCH,
        I_STREAM,
        I_DRAIN,
        I_DONE
    } state_t;

    state_t state, next_state;

    logic load_ok, start_ok;
    logic invalid_load, invalid_start, rejected_busy_cmd, result_overrun;
    logic [3:0] weight_sent;
    logic [7:0] input_sent, results, target;
    logic [63:0] bias;
    logic [1:0] mode;
    logic [17:0] status, next_status;

    // commands
    assign load_ok = (state == IDLE) && cmd_load && (weight_count == 4'd8);
    assign start_ok = (state == IDLE) && cmd_start && !cmd_load && weights_loaded && (input_count != 8'd0) && (input_count <= 8'd128);

    assign invalid_load = (state == IDLE) && cmd_load && (weight_count != 4'd8);
    assign invalid_start = (state == IDLE) && cmd_start && !cmd_load && (!weights_loaded || (input_count == 8'd0) || (input_count > 8'd128));
    assign rejected_busy_cmd = (state != IDLE) && (cmd_load || cmd_start);

    // progress
    assign weight_last = array_load && (weight_sent == 4'd7);
    assign input_last = input_pop && (input_sent == (target - 8'd1));
    assign outputs_seen = (target != 8'd0) && (results == target);
    assign result_accept = result_gate && array_out_valid && output_buffer_ready && (results < target);
    assign result_overrun = result_gate && array_out_valid && (!output_buffer_ready || (results >= target));

    // state register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            state <= IDLE;
        end
        else begin
            state <= next_state;
        end
    end

    // fsm
    always_comb begin
        next_state = state;
        busy = 1'b0;
        weight_fetch = 1'b0;
        array_load = 1'b0;
        load_done = 1'b0;
        input_rearm = 1'b0;
        input_prime = 1'b0;
        array_input_valid = 1'b0;
        input_pop = 1'b0;
        result_gate = 1'b0;
        run_done = 1'b0;

        case (state)
            IDLE: begin
                if (load_ok) begin
                    next_state = W_WAIT;
                end
                else if (start_ok) begin
                    next_state = I_WAIT;
                end
            end

            W_WAIT: begin
                busy = 1'b1;
                if (mem_idle) begin
                    next_state = W_PREFETCH;
                end
            end

            W_PREFETCH: begin
                busy = 1'b1;
                weight_fetch = 1'b1;
                if (weight_prefetched) begin
                    next_state = W_STREAM;
                end
            end

            W_STREAM: begin
                busy = 1'b1;
                array_load = 1'b1;
                if (weight_last) begin
                    next_state = W_DONE;
                end
            end

            W_DONE: begin
                busy = 1'b1;
                load_done = 1'b1;
                next_state = IDLE;
            end

            I_WAIT: begin
                busy = 1'b1;
                if (mem_idle) begin
                    next_state = I_LAUNCH;
                end
            end

            I_LAUNCH: begin
                busy = 1'b1;
                input_rearm = 1'b1;
                next_state = I_PREFETCH;
            end

            I_PREFETCH: begin
                busy = 1'b1;
                input_prime = 1'b1;
                if (input_prefetched) begin
                    next_state = I_STREAM;
                end
            end

            I_STREAM: begin
                busy = 1'b1;
                input_prime = 1'b1;
                array_input_valid = 1'b1;
                input_pop = 1'b1;
                result_gate = 1'b1;
                if (input_last) begin
                    next_state = I_DRAIN;
                end
            end

            I_DRAIN: begin
                busy = 1'b1;
                result_gate = 1'b1;
                if (outputs_stored && outputs_seen) begin
                    next_state = I_DONE;
                end
            end

            I_DONE: begin
                busy = 1'b1;
                run_done = 1'b1;
                next_state = IDLE;
            end

            default: begin
                next_state = IDLE;
            end
        endcase
    end

    // counters and configuration
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            weight_sent <= 0;
            input_sent <= 0;
            results <= 0;
            target <= 0;
            bias <= 0;
            mode <= 0;
        end
        else begin
            if (array_load) begin
                weight_sent <= weight_sent + 4'd1;
            end
            if (load_done) begin
                weight_sent <= 0;
            end
            if (input_rearm) begin
                input_sent <= 0;
                results <= 0;
                target <= input_count;
            end
            else begin
                if (input_pop) begin
                    input_sent <= input_sent + 8'd1;
                end
                if (result_accept) begin
                    results <= results + 8'd1;
                end
            end
            if (start_ok) begin
                bias <= bias_data;
                mode <= activation_mode;
            end
        end
    end

    // status and errors
    always_comb begin
        next_status = status;

        if (error_read_complete) begin
            next_status[17:2] = 0;
        end
        next_status[17:2] = next_status[17:2] | error_event;

        if (invalid_load || invalid_start) begin
            next_status[2] = 1'b1;
        end
        if (result_overrun) begin
            next_status[3] = 1'b1;
        end
        if (rejected_busy_cmd) begin
            next_status[5] = 1'b1;
        end
        if (load_ok) begin
            next_status[1] = 1'b0;
        end
        if (load_done) begin
            next_status[1] = 1'b1;
        end
        if (start_ok) begin
            next_status[0] = 1'b0;
        end
        if (run_done) begin
            next_status[0] = 1'b1;
        end

        for (int i = 0; i < 8; i++) begin
            if (result_accept && (array_out_data[(8*i)+3 +: 4] == 4'hf)) begin
                if (array_out_data[(8*i) +: 3] != 3'b000) begin
                    next_status[10] = 1'b1;
                end
                else begin
                    next_status[11] = 1'b1;
                end
            end
        end
    end

    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            status <= 0;
        end
        else begin
            status <= next_status;
        end
    end

    // array data
    always_comb begin
        array_data = 0;
        if (array_load) begin
            array_data = weight_word;
        end
        else if (array_input_valid) begin
            array_data = input_word;
        end
    end

    assign array_bias = bias;
    assign array_mode = mode;
    assign inference_done = status[0];
    assign weights_loaded = status[1];
    assign error_flags = status[17:2];

endmodule


