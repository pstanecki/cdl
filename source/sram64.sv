`timescale 1ns / 10ps

module sram64 (
    input logic clk, n_rst,
    input logic request_valid, request_write,
    input logic [9:0] request_address,
    input logic [63:0] request_data,
    output logic request_ready,
    output logic response_valid, response_error,
    output logic [63:0] response_data
);

    typedef enum logic [1:0] {
        IDLE,
        ACTIVE,
        RELEASE
    } state_t;

    state_t state, next_state;

    logic [9:0] address;
    logic [63:0] write_data;
    logic write_mode;
    logic low_done, high_done;
    logic low_failed, high_failed, active_started;
    logic [31:0] low_read, high_read;
    logic [31:0] low_data, high_data;
    logic [1:0] low_state, high_state;
    logic low_read_enable, high_read_enable;
    logic low_write_enable, high_write_enable;

    assign request_ready = (state == IDLE) && ((low_state == 2'd0) || (low_state == 2'd3)) && ((high_state == 2'd0) || (high_state == 2'd3));
    assign low_read_enable = (state == ACTIVE) && !write_mode && !low_done && !low_failed && !(active_started && (low_state == 2'd3));
    assign high_read_enable = (state == ACTIVE) && !write_mode && !high_done && !high_failed && !(active_started && (high_state == 2'd3));
    assign low_write_enable = (state == ACTIVE) && write_mode && !low_done && !low_failed && !(active_started && (low_state == 2'd3));
    assign high_write_enable = (state == ACTIVE) && write_mode && !high_done && !high_failed && !(active_started && (high_state == 2'd3));

    sram1024x32_wrapper LOW_SRAM (
        .clk(clk),
        .n_rst(n_rst),
        .address(address),
        .read_enable(low_read_enable),
        .write_enable(low_write_enable),
        .write_data(write_data[31:0]),
        .read_data(low_data),
        .sram_state(low_state)
    );

    sram1024x32_wrapper HIGH_SRAM (
        .clk(clk),
        .n_rst(n_rst),
        .address(address),
        .read_enable(high_read_enable),
        .write_enable(high_write_enable),
        .write_data(write_data[63:32]),
        .read_data(high_data),
        .sram_state(high_state)
    );

    // state register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            state <= IDLE;
        end
        else begin
            state <= next_state;
        end
    end

    // next state
    always_comb begin
        next_state = state;

        case (state)
            IDLE: begin
                if (request_valid && request_ready) begin
                    next_state = ACTIVE;
                end
            end

            ACTIVE: begin
                if (active_started &&
                    (low_done || low_failed || (low_state == 2'd2) ||
                     (low_state == 2'd3)) &&
                    (high_done || high_failed || (high_state == 2'd2) ||
                     (high_state == 2'd3))) begin
                    next_state = RELEASE;
                end
            end

            RELEASE: begin
                if (((low_state == 2'd0) || (low_state == 2'd3)) &&
                    ((high_state == 2'd0) || (high_state == 2'd3))) begin
                    next_state = IDLE;
                end
            end

            default: begin
                next_state = IDLE;
            end
        endcase
    end

    // transaction registers
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            address <= 0;
            write_data <= 0;
            write_mode <= 0;
            low_done <= 0;
            high_done <= 0;
            low_failed <= 0;
            high_failed <= 0;
            active_started <= 0;
            low_read <= 0;
            high_read <= 0;
            response_data <= 0;
            response_valid <= 0;
            response_error <= 0;
        end
        else begin
            response_valid <= 0;
            response_error <= 0;

            if ((state == IDLE) && request_valid && request_ready) begin
                address <= request_address;
                write_data <= request_data;
                write_mode <= request_write;
                low_done <= 0;
                high_done <= 0;
                low_failed <= 0;
                high_failed <= 0;
                active_started <= 0;
            end

            if (state == ACTIVE) begin
                active_started <= 1'b1;

                if (active_started) begin
                    if ((low_state == 2'd2) && !low_done) begin
                        low_done <= 1;
                        low_read <= low_data;
                    end

                    if ((high_state == 2'd2) && !high_done) begin
                        high_done <= 1;
                        high_read <= high_data;
                    end

                    if ((low_state == 2'd3) && !low_failed) begin
                        low_failed <= 1'b1;
                    end

                    if ((high_state == 2'd3) && !high_failed) begin
                        high_failed <= 1'b1;
                    end

                    if ((low_done || low_failed || (low_state == 2'd2) || (low_state == 2'd3)) && (high_done || high_failed || (high_state == 2'd2) || (high_state == 2'd3))) begin
                        response_valid <= 1'b1;

                        if (low_failed || high_failed || (low_state == 2'd3) || (high_state == 2'd3)) begin
                            response_error <= 1'b1;
                        end
                        else begin
                            response_data <= {
                                high_done ? high_read : high_data,
                                low_done ? low_read : low_data
                            };
                        end
                    end
                end
            end
        end
    end

endmodule


