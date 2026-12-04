`timescale 1ns / 10ps

module ahb_subordinate_acc (
    input logic clk,
    input logic n_rst,

    input logic        hsel,
    input logic [9:0]  haddr,
    input logic [1:0]  htrans,
    input logic [1:0]  hsize,
    input logic [2:0]  hburst,
    input logic  hwrite,
    input logic [63:0] hwdata,
    output logic [63:0] hrdata,
    output logic hready,
    output logic hresp,

    input  logic busy,
     input  logic  inference_done,
    input  logic weights_done,
    input  logic buffer_occupancy_error,
    input  logic overrun_error,
    input  logic nan_result,
    input  logic inf_result,
    output logic start_inference,
    output logic load_weights,
    output logic [63:0] bias,
    output logic [2:0]  activation_mode,

    output logic write_weights,
    output logic write_inputs,
    output logic read_outputs,
    output logic [63:0] write_data,
    input  logic transfer_done,
    input  logic transfer_failed,
    input  logic [63:0] read_data,
    output logic clear_errors
);

    logic controller_request;
    logic transfer_valid;
    logic [9:0]  haddr_reg;
    logic write_en, read_en;
    logic addr_error_reg;
    logic error_second, next_error_second;
    logic read_buffered, next_read_buffered;
    logic write_buffered;
    logic [63:0] weight_reg, input_reg;
    logic [1:0]  control, next_control;
    logic [15:0] error_reg, next_error_reg;
    logic data_ready, next_data_ready;
    logic [63:0] next_bias, next_hrdata;
    logic [2:0]  next_activation_mode;

    logic addr_error;
    logic accept_transfer, transfer_complete;
    logic memory_transfer, engine_busy;
    logic command_request, busy_error, local_error, transfer_error;
    // logic clear_errors;
    logic memory_access, capture_write;
    logic buffer_read_complete;
    logic [63:0] address_read_data;
    logic [15:0] error_events;
    logic [1:0]  next_status;

    // address check
    always_comb begin
        case (haddr)
            10'h000, 10'h008: addr_error = !hwrite || (hsize != 2'b11);
            10'h010: addr_error = (hsize != 2'b11);
            10'h018: addr_error = hwrite || (hsize != 2'b11);
            10'h020:addr_error = hwrite || (hsize != 2'b01);
            10'h022, 10'h024: addr_error = (hsize != 2'b00);
            10'h023:addr_error = hwrite || (hsize != 2'b00);
            default: addr_error = 1'b1;
        endcase
    end
// request side: independent of transfer_done / transfer_failed
always_comb begin
    memory_transfer = (haddr_reg == 10'h000) || (haddr_reg == 10'h008) ||
                      (haddr_reg == 10'h018);
    engine_busy     = busy || (|control);
    command_request = write_en && (haddr_reg == 10'h022) && (|hwdata[17:16]);
    busy_error      = transfer_valid && !addr_error_reg && !error_second &&
                      !read_buffered && engine_busy &&
                      (memory_transfer || command_request);
    local_error     = addr_error_reg || busy_error;
    memory_access   = transfer_valid && memory_transfer && !local_error &&
                      !error_second && !read_buffered;
    capture_write      = memory_access && write_en && !write_buffered;
    controller_request = memory_access && (!write_en || write_buffered);
    write_weights = controller_request && write_en  && (haddr_reg == 10'h000);
    write_inputs  = controller_request && write_en  && (haddr_reg == 10'h008);
    read_outputs  = controller_request && !write_en && (haddr_reg == 10'h018);
    write_data    = (haddr_reg == 10'h000) ? weight_reg : input_reg;
end

// response side: reads transfer_done / transfer_failed
always_comb begin
    hready = 1'b1;
    hresp  = 1'b0;
    transfer_error = local_error ||
                     (controller_request && transfer_done && transfer_failed);

    if (transfer_valid) begin
        if (error_second)            hresp = 1'b1;
        else if (transfer_error) begin hready = 1'b0; hresp = 1'b1; end
        else if (memory_transfer) begin
            if (write_en) hready = write_buffered && transfer_done;
            else          hready = read_buffered;
        end
    end

    accept_transfer   = hready && hsel && htrans[1];
    transfer_complete = transfer_valid && hready && !hresp;
    read_en           = accept_transfer && !hwrite && !addr_error;

    buffer_read_complete = controller_request && !write_en &&
                           transfer_done && !transfer_failed;
    next_read_buffered = read_buffered;
    if (hready)                    next_read_buffered = 1'b0;
    else if (buffer_read_complete) next_read_buffered = 1'b1;
end

    // // transfer control logic
    // always_comb begin
    //     memory_transfer = (haddr_reg == 10'h000) ||
    //                       (haddr_reg == 10'h008) ||
    //                       (haddr_reg == 10'h018);
    //     engine_busy = busy || (|control);
    //     command_request = write_en && (haddr_reg == 10'h022) &&
    //                       (|hwdata[17:16]);
    //     busy_error = transfer_valid && !addr_error_reg &&
    //                  !error_second && !read_buffered && engine_busy &&
    //                  (memory_transfer || command_request);
    //     local_error = addr_error_reg || busy_error;
    //     memory_access = transfer_valid && memory_transfer &&
    //                     !local_error && !error_second && !read_buffered;
    //     capture_write = memory_access && write_en && !write_buffered;
    //     controller_request = memory_access && (!write_en || write_buffered);
    //     write_weights = controller_request && write_en &&
    //                     (haddr_reg == 10'h000);
    //     write_inputs = controller_request && write_en &&
    //                    (haddr_reg == 10'h008);
    //     read_outputs = controller_request && !write_en &&
    //                    (haddr_reg == 10'h018);
    //     write_data = (haddr_reg == 10'h000) ? weight_reg : input_reg;

    //     hready = 1'b1;
    //     hresp = 1'b0;
    //     transfer_error = local_error ||
    //                      (controller_request && transfer_done && transfer_failed);

    //     if (transfer_valid) begin
    //         if (error_second) begin
    //             hresp = 1'b1;
    //         end else if (transfer_error) begin
    //             hready = 1'b0;
    //             hresp = 1'b1;
    //         end else if (memory_transfer) begin
    //             if (write_en)
    //                 hready = write_buffered && transfer_done;
    //             else
    //                 hready = read_buffered;
    //         end
    //     end

    //     accept_transfer = hready && hsel && htrans[1];
    //     transfer_complete = transfer_valid && hready && !hresp;
    //     read_en = accept_transfer && !hwrite && !addr_error;

    //     buffer_read_complete = controller_request && !write_en &&
    //                            transfer_done && !transfer_failed;
    //     next_read_buffered = read_buffered;
    //     if (hready)
    //         next_read_buffered = 1'b0;
    //     else if (buffer_read_complete)
    //         next_read_buffered = 1'b1;
    // end

    // write control logic
    always_comb begin
        next_bias = bias;
        next_control = control;
        next_activation_mode = activation_mode;
        start_inference = 1'b0;
        load_weights = 1'b0;

        if (inference_done)
            next_control[0] = 1'b0;
        if (weights_done)
            next_control[1] = 1'b0;

        if (transfer_complete && write_en) begin
            case (haddr_reg)
                10'h010: next_bias = hwdata;
                10'h022: begin
                    next_control = hwdata[17:16];
                    start_inference = hwdata[16];
                    load_weights = hwdata[17];
                end
                10'h024: next_activation_mode = {1'b0, hwdata[33:32]};
                default: ;
            endcase
        end

        next_data_ready = data_ready;
        if (inference_done)
            next_data_ready = 1'b1;
        if (start_inference)
            next_data_ready = 1'b0;
    end

    // error control logic
    always_comb begin
        clear_errors = transfer_complete && !write_en &&
                       (haddr_reg == 10'h020);

        next_error_second = transfer_valid && hresp && !hready;
        error_events = '0;
        error_events[0] = buffer_occupancy_error;
        error_events[1] = overrun_error;
        error_events[3] = busy_error;
        error_events[8] = nan_result;
        error_events[9] = inf_result;

        next_error_reg = error_reg;
        if (clear_errors)
            next_error_reg = '0;
        next_error_reg = next_error_reg | error_events;
    end

    // read control logic
    always_comb begin
        next_status = '0;
        next_status[0] = next_data_ready;
        next_status[1] = busy || (|next_control);

        address_read_data = '0;
        case (haddr)
            10'h010: address_read_data = next_bias;
            10'h020: address_read_data[15:0] = next_error_reg;
            10'h022: address_read_data[17:16] = next_control;
            10'h023: address_read_data[25:24] = next_status;
            10'h024: address_read_data[34:32] = next_activation_mode;
            default: ;
        endcase

        next_hrdata = hrdata;
        if (hready) begin
            next_hrdata = '0;
            if (read_en) begin
                next_hrdata = address_read_data;
            end
        end else if (buffer_read_complete) begin
            next_hrdata = read_data;
        end else if (hresp) begin
            next_hrdata = '0;
        end
    end

    // data ready register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            data_ready <= 1'b0;
        end else begin
            data_ready <= next_data_ready;
        end
    end

    // error phase register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst)
            error_second <= 1'b0;
        else
            error_second <= next_error_second;
    end

    // buffered read register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst)
            read_buffered <= 1'b0;
        else
            read_buffered <= next_read_buffered;
    end

    // buffered write flag
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst)
            write_buffered <= 1'b0;
        else if (hready)
            write_buffered <= 1'b0;
        else if (capture_write)
            write_buffered <= 1'b1;
    end

    // weight register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst)
            weight_reg <= '0;
        else if (capture_write && haddr_reg == 10'h000)
            weight_reg <= hwdata;
    end

    // input register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst)
            input_reg <= '0;
        else if (capture_write && haddr_reg == 10'h008)
            input_reg <= hwdata;
    end

    // transfer valid register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            transfer_valid <= 1'b0;
        end else if (hready) begin
            transfer_valid <= hsel && htrans[1];
        end
    end

    // write enable register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            write_en <= 1'b0;
        end else if (hready) begin
            write_en <= hsel && htrans[1] && hwrite;
        end
    end

    // haddr register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            haddr_reg <= '0;
        end else if (accept_transfer) begin
            haddr_reg <= haddr;
        end
    end

    // address error register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            addr_error_reg <= 1'b0;
        end else if (accept_transfer) begin
            addr_error_reg <= addr_error;
        end
    end

    // bias register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            bias <= '0;
        end else begin
            bias <= next_bias;
        end
    end

    // control register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            control <= '0;
        end else begin
            control <= next_control;
        end
    end

    // activation register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            activation_mode <= '0;
        end else begin
            activation_mode <= next_activation_mode;
        end
    end

    // error register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            error_reg <= '0;
        end else begin
            error_reg <= next_error_reg;
        end
    end

    // read data register
    always_ff @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            hrdata <= '0;
        end else begin
            hrdata <= next_hrdata;
        end
    end

endmodule
