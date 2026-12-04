`timescale 1ns / 10ps

/* verilator coverage_off */

module tb_systolic_integration();

    localparam CLK_PERIOD = 10ns;
    localparam MAX_AHB_WAIT = 5000;
    localparam MAX_POLL = 1500;
    localparam LATENCY_LIMIT = 55; // change to 63 if we do the up-conversion bonus

    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars;
    end
  // ahb signals
    logic hsel, hwrite;
    logic [9:0] haddr;
    logic [1:0] htrans, hsize;
    logic [2:0] hburst;
    logic [63:0] hwdata, hrdata;
    logic hready, hresp;

    integer error_count = 0;
    integer cycle_count = 0;
    string test_case;
    logic [63:0] test_inputs [0:127];
    logic [63:0] expected_outputs [0:127];
    logic [63:0] weight_matrix [0:7];

    logic clk, n_rst;

    // clockgen
    always begin
        clk = 0;
        #(CLK_PERIOD / 2.0);
        clk = 1;
        #(CLK_PERIOD / 2.0);
    end

    task reset_dut;
    begin
        n_rst = 0;
        hsel = 0;
        haddr = 0;
        htrans = 0;
        hsize = 0;
        hburst = 0;
        hwrite = 0;
        hwdata = 0;
        @(posedge clk);
        @(posedge clk);
        @(negedge clk);
        n_rst = 1;
        @(posedge clk);
        @(posedge clk);
    end
    endtask


    // make sure the top level has these ahb ports
    // only testing the external ahb interface here
    systolic_integration #() DUT (.*);

    always @(posedge clk or negedge n_rst) begin
        if (!n_rst) begin
            cycle_count <= 0;
        end
        else begin
            cycle_count <= cycle_count + 1;
        end
    end

    // report errors and keep testing
    task check_result(
        input logic condition,
        input string message
    );
    begin
        if (condition !== 1'b1) begin
            error_count = error_count + 1;
            $error("%s: %s", test_case, message);
        end
    end
    endtask

    // one ahb transfer at a time
    // send the address first, then the data
    // keep hready low until the buffer finishes the transfer
    task ahb_transfer(
        input logic write_en,
        input logic [9:0] address,
        input logic [1:0] size,
        input logic [63:0] write_value,
        output logic [63:0] read_value,
        output logic failed,
        output integer finish_cycle
    );
        logic saw_error_phase;
        logic finished;
    begin
        read_value = 0;
        failed = 0;
        finish_cycle = 0;
        saw_error_phase = 0;
        finished = 0;

        // address phase
        @(negedge clk);
        hsel = 1;
        htrans = 2'b10;
        haddr = address;
        hsize = size;
        hburst = 0;
        hwrite = write_en;
        hwdata = 0;
        @(posedge clk);
        #1;

        // data phase
        // small delay to let the signals update
        @(negedge clk);
        hsel = 0;
        htrans = 0;
        haddr = 0;
        hwrite = 0;
        hwdata = write_value;
        #1;

        for (int i = 0; i < MAX_AHB_WAIT; i++) begin
            if (hresp && !hready) begin
                saw_error_phase = 1;
            end

            if (hready) begin
                read_value = hrdata;
                failed = hresp;

                if (failed && !saw_error_phase) begin
                    check_result(0, "AHB error missing first response phase");
                end

                @(posedge clk);
                #1;
                finish_cycle = cycle_count;
                finished = 1;
                break;
            end

            @(posedge clk);
            #1;
            @(negedge clk);
            #1;
        end

        if (!finished) begin
            $fatal(1, "AHB timeout at address %03h", address);
        end
    end
    endtask

    // ahb write
    task write_reg(
        input logic [9:0] address,
        input logic [1:0] size,
        input logic [63:0] data
    );
        logic [63:0] ignored;
        logic failed;
        integer finish_cycle;
    begin
        ahb_transfer(1, address, size, data, ignored, failed, finish_cycle);

        if (failed) begin
            error_count = error_count + 1;
            $error("%s: write failed at %03h", test_case, address);
        end
    end
    endtask

    // ahb read
    task read_reg(
        input logic [9:0] address,
        input logic [1:0] size,
        output logic [63:0] data
    );
        logic failed;
        integer finish_cycle;
    begin
        ahb_transfer(0, address, size, 64'd0, data, failed, finish_cycle);

        if (failed) begin
            error_count = error_count + 1;
            $error("%s: read failed at %03h", test_case, address);
        end
    end
    endtask

    // control register at 0x22
    // bit 0 starts inference, bit 1 loads the weights
    task write_control(
        input logic [1:0] command,
        output integer finish_cycle
    );
        logic [63:0] ignored;
        logic failed;
    begin
        ahb_transfer(1, 10'h022, 2'b00, (64'(command) << 16), ignored, failed, finish_cycle);
        check_result(!failed, "control register write failed");
    end
    endtask

    // status register at 0x23
    // bit 0 = done, bit 1 = busy
    task read_status(output logic [1:0] status);
        logic [63:0] data;
    begin
        read_reg(10'h023, 2'b00, data);
        status = data[25:24];
    end
    endtask

    // wait for weight loading to finish
    // load command should clear once load_done goes high
    task wait_weights_loaded;
        logic [1:0] status;
        logic saw_busy;
        logic finished;
    begin
        saw_busy = 0;
        finished = 0;

        for (int i = 0; i < MAX_POLL; i++) begin
            read_status(status);

            if (status[1]) begin
                saw_busy = 1;
            end

            if (saw_busy && !status[1]) begin
                finished = 1;
                break;
            end
        end

        if (!finished) begin
            $fatal(1, "weight loading did not complete");
        end
    end
    endtask

    // load eight weight rows
    // 0 = zero, 1 = identity, 2 = given matrix
    // check the row order against the final array connections
    task load_weights(input integer kind);
        logic [63:0] row_data;
        integer command_cycle;
    begin
        for (int row = 0; row < 8; row++) begin
            row_data = 0;

            if (kind == 1) begin
                row_data[(row * 8) +: 8] = 8'h38;
            end
            else if (kind == 2) begin
                row_data = weight_matrix[row];
            end

            write_reg(10'h000, 2'b11, row_data);
        end

        write_control(2'b10, command_cycle);
        wait_weights_loaded;
    end
    endtask

    // fp8 values for the identity tests
    function logic [7:0] sample_byte(input integer index);
    begin
        case (index % 16)
            0: sample_byte = 8'h00;
            1: sample_byte = 8'h20;
            2: sample_byte = 8'h28;
            3: sample_byte = 8'h2c;
            4: sample_byte = 8'h30;
            5: sample_byte = 8'h34;
            6: sample_byte = 8'h38;
            7: sample_byte = 8'h3c;
            8: sample_byte = 8'h40;
            9: sample_byte = 8'h44;
            10: sample_byte = 8'h48;
            11: sample_byte = 8'h4c;
            12: sample_byte = 8'h50;
            13: sample_byte = 8'h54;
            14: sample_byte = 8'h58;
            default: sample_byte = 8'h5c;
        endcase
    end
    endfunction

    // compare the eight fp8 bytes in each output
    // row 0 should be in bits [7:0]
    task check_vector(
        input integer index,
        input logic [63:0] actual,
        input logic [63:0] expected
    );
        logic [7:0] a, e;
    begin
        for (int lane = 0; lane < 8; lane++) begin
            a = actual[(lane * 8) +: 8];
            e = expected[(lane * 8) +: 8];

            // any nan payload is fine
            if ((e[6:3] == 4'hf) && (e[2:0] != 0)) begin
                if ((a[6:3] !== 4'hf) || (a[2:0] === 3'd0) || (^a[2:0] === 1'bx)) begin
                    error_count = error_count + 1;
                    $error("%s: vector %0d lane %0d expected nan, got %02h", test_case, index, lane, a);
                end
            end
            else begin
                if (a !== e) begin
                    error_count = error_count + 1;
                    $error("%s: vector %0d lane %0d expected %02h, got %02h", test_case, index, lane, e, a);
                end
            end
        end
    end
    endtask

    // write inputs, start inference and check outputs
    // ahb writes should finish only after the buffer accepts the data
    task run_inference(
        input integer count,
        input integer mode,
        input logic [63:0] bias,
        input string name
    );
        logic [1:0] status;
        logic [63:0] result;
        logic finished;
        logic saw_busy;
        integer start_cycle;
        integer observed_cycle;
        integer latency;
    begin
        test_case = name;
        $display("TEST: %s", test_case);

        write_reg(10'h010, 2'b11, bias);
        write_reg(10'h024, 2'b00, (64'(mode) << 32));

        for (int i = 0; i < count; i++) begin
            write_reg(10'h008, 2'b11, test_inputs[i]);
        end

        write_control(2'b01, start_cycle);

        finished = 0;
        saw_busy = 0;
        observed_cycle = 0;

        for (int i = 0; i < MAX_POLL; i++) begin
            read_status(status);

            if (status[1]) begin
                saw_busy = 1;
            end

            if (status[0]) begin
                observed_cycle = cycle_count;
                finished = 1;
                break;
            end
        end

        if (!finished) begin
            $fatal(1, "inference timeout in %s", test_case);
        end

        check_result(saw_busy, "busy status not observed");

        latency = observed_cycle - start_cycle;

        $display("INFERENCE: %0d vectors, done observed after %0d cycles", count, latency);

        // polling adds a few cycles
        // check the exact 55 cycle limit in the waveform too
        if (count <= 8) begin
            if (latency > LATENCY_LIMIT + 4) begin
                error_count = error_count + 1;
                $error("%s: observed latency %0d is above limit %0d plus polling allowance", test_case, latency, LATENCY_LIMIT);
            end
            else if (latency > LATENCY_LIMIT) begin
                $display("NOTE: check exact %0d-cycle timing in waveform", LATENCY_LIMIT);
            end
        end

        for (int i = 0; i < count; i++) begin
            read_reg(10'h018, 2'b11, result);
            check_vector(i, result, expected_outputs[i]);
        end
    end
    endtask

    // test 1: registers and invalid ahb accesses
    // error response should stall for one cycle
    task test_ahb;
        logic [63:0] data, ignored;
        logic failed;
        logic [1:0] status;
        integer finish_cycle;
    begin
        test_case = "ahb register and error checks";
        $display("TEST: %s", test_case);

        read_status(status);
        check_result(status === 2'b00, "status not cleared by reset");
        write_reg(10'h010, 2'b11, 64'h0001020304050607);
        read_reg(10'h010, 2'b11, data);
        check_result(data === 64'h0001020304050607, "bias readback incorrect");
        write_reg(10'h024, 2'b00, (64'd3 << 32));
        read_reg(10'h024, 2'b00, data);

        check_result(data[34:32] === 3'd3, "activation register incorrect");

        // write to a read-only register
        ahb_transfer(1, 10'h023, 2'b00, 64'hff, ignored, failed, finish_cycle);
        check_result(failed, "write to read-only status did not error");

        // read from a write-only register
        ahb_transfer(0, 10'h000, 2'b11, 0, ignored, failed, finish_cycle);
        check_result(failed, "read from write-only weight register did not error");

        // invalid address
        ahb_transfer(0, 10'h03f, 2'b11, 0, ignored, failed, finish_cycle);
        check_result(failed, "invalid address did not error");
    end
    endtask

    // test 2: zero weights and zero input
    task test_zero;
    begin
        test_case = "zero matrix";
        $display("TEST: %s", test_case);

        load_weights(0);

        test_inputs[0] = 64'd0;
        expected_outputs[0] = 64'd0;

        run_inference(1, 0, 64'd0, "zero matrix inference");
    end
    endtask

    // test 3: identity matrix with eight vectors
    task test_identity;
    begin
        test_case = "identity matrix";
        $display("TEST: %s", test_case);

        load_weights(1);

        for (int i = 0; i < 8; i++) begin
            test_inputs[i] = 0;

            for (int lane = 0; lane < 8; lane++) begin
                test_inputs[i][(lane * 8) +: 8] = sample_byte(i + lane);
            end

            expected_outputs[i] = test_inputs[i];
        end

        run_inference(8, 2, 64'd0, "identity matrix 8 vectors");
    end
    endtask

    // test 4: all four activation modes
    task test_activation;
    begin
        test_case = "activation modes";
        $display("TEST: %s", test_case);

        load_weights(1);
        test_inputs[0] = 64'ha850b048c040b838;

        // relu
        expected_outputs[0] = 64'h0050004800400038;
        run_inference(1, 0, 0, "relu activation");

        // binary
        expected_outputs[0] = 64'h0038003800380038;
        run_inference(1, 1, 0, "binary activation");

        // identity
        expected_outputs[0] = test_inputs[0];
        run_inference(1, 2, 0, "identity activation");

        // leaky relu
        expected_outputs[0] = 64'h9850a048b040a838;
        run_inference(1, 3, 0, "leaky relu activation");
    end
    endtask

    // test 5: mandatory 8x4 matrix from piazza
    // this uses the real array, not the mock array
    // results should use round-to-nearest, ties-to-even
    task test_piazza;
        logic [63:0] error_data;
    begin
        test_case = "mandatory 8x4 matrix";
        $display("TEST: %s", test_case);

        // eight weight rows
        weight_matrix[0] = 64'h3838383838383838;
        weight_matrix[1] = 64'h3030303030303030;
        weight_matrix[2] = 64'hb838b838b838b838;
        weight_matrix[3] = 64'h2828282828282828;
        weight_matrix[4] = 64'h000000000000b040;
        weight_matrix[5] = 64'h3838383800000000;
        weight_matrix[6] = 64'hb0b0b0b0b0b0b0b0;
        weight_matrix[7] = 64'h5850484038302820;

        load_weights(2);

        // four input columns
        // row 0 goes in the lowest byte
        test_inputs[0] = 64'h4828c04430b84038;
        test_inputs[1] = 64'h0000000068686868;
        test_inputs[2] = 64'h38383838387f3838;
        test_inputs[3] = 64'h3030303030303058;

        // expected results after bias and leaky relu
        expected_outputs[0] = 64'h68b94a3a40b14950;
        expected_outputs[1] = 64'h6fe0006c68a87078;
        expected_outputs[2] = 64'h7f7f7f7f7f7f7f7f;
        expected_outputs[3] = 64'h59c240604a56525a;

        run_inference(4, 3, 64'h38b0002800b83000, "8x4 matrix, bias and leaky relu");

        // check nan and infinity flags
        read_reg(10'h020, 2'b01, error_data);

        check_result(error_data[8] === 1'b1, "nan result error flag missing");

        check_result(error_data[9] === 1'b1, "infinity result error flag missing");

        // error flags should clear after reading
        read_reg(10'h020, 2'b01, error_data);

        check_result(error_data[9:8] === 2'b00, "reading error register did not clear flags");
    end
    endtask

    // test 6: 128 vector bonus
    // check every output and make sure the order is right
    // also check array_input_valid has no bubbles in the waveform
    task test_128_vectors;
    begin
        test_case = "128 vector bonus";
        $display("TEST: %s", test_case);

        load_weights(1);

        for (int i = 0; i < 128; i++) begin
            test_inputs[i] = 0;

            for (int lane = 0; lane < 8; lane++) begin
                if (lane == 0) begin
                    test_inputs[i][(lane * 8) +: 8] =
                        sample_byte(i % 16);
                end
                else if (lane == 1) begin
                    test_inputs[i][(lane * 8) +: 8] =
                        sample_byte((i / 16) + 8);
                end
                else begin
                    test_inputs[i][(lane * 8) +: 8] =
                        sample_byte((i + 3 * lane) % 16);
                end
            end

            expected_outputs[i] = test_inputs[i];
        end

        run_inference(128, 2, 64'd0, "128 vector identity inference");
    end
    endtask

    // test 7: narrow ahb transfer
    // the current ahb block rejects these, so it might fail at first
    // needs updated size handling in the ahb block
    task test_narrow_transfer;
        logic [63:0] ignored;
        logic failed;
        integer finish_cycle;
    begin
        test_case = "narrow vector access";
        $display("TEST: %s", test_case);

        ahb_transfer(1, 10'h001, 2'b00, 64'h0000000000003800, ignored, failed, finish_cycle);

        check_result(!failed, "byte-sized weight access rejected");
    end
    endtask

    // test 8: reset during inference
    // busy and done should clear after reset
    task test_reset_during_run;
        integer command_cycle;
        logic [1:0] status;
    begin
        test_case = "reset during inference";
        $display("TEST: %s", test_case);

        load_weights(1);

        for (int i = 0; i < 8; i++) begin
            write_reg(10'h008, 2'b11, 64'h3838383838383838);
        end

        write_control(2'b01, command_cycle);

        repeat (5) @(negedge clk);

        reset_dut;
        read_status(status);

        check_result(status === 2'b00, "reset did not clear busy or completion status");
    end
    endtask

    // run all the top-level tests
    // try source sim first and then post-syn
    initial begin
        n_rst = 1;
        hsel = 0;
        haddr = 0;
        htrans = 0;
        hsize = 0;
        hburst = 0;
        hwrite = 0;
        hwdata = 0;

        reset_dut;


        test_ahb();

        reset_dut;
        // test_zero();

        test_identity;
        // test_activation;
        // test_piazza;
        // test_128_vectors;

        // reset_dut;
        // test_narrow_transfer;

        // reset_dut;
        // test_reset_during_run;

        if (error_count == 0) begin
            $display("All Top-Level Accelerator Checks Passed");
        end
        else begin
            $display("Top-Level Accelerator Tests Failed: %0d errors", error_count);
        end

        $finish;
    end

    // timeout
    initial begin
        #4000000ns;
        $fatal(1, "top-level accelerator testbench timeout");
    end

endmodule

/* verilator coverage_on */
