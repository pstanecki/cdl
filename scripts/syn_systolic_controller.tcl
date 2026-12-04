CAPI=2:
name: "u337mg032:ece337:systolic_controller:1.0.0"
description: ""

filesets:
    rtl:
        files:
            - "source/float_pkg.sv"
            - "source/systolic_controller.sv"
        file_type: systemVerilogSource
        depend:
            - "u337mg032:ece337:ahb_subordinate_acc:1.0.0"
            - "u337mg032:ece337:sram64_bank:1.0.0"
            - "u337mg032:ece337:systolic_controller:1.0.0"
    synth:
        depend:
            - "ece337:tech:AMI_05_LIB"
            - "u337mg032:ece337:systolic_controller_syn"

    tb:
        files:
            - "testbench/tb_systolic_controller.sv"
            - "waves/systolic_controller.do": { file_type: user }
            - "waves/systolic_controller.gtkw": { file_type: user }
        file_type: systemVerilogSource
        depend:
            - "u337mg032:ece337:questafiles"
            - "ece337:course-lib:ahb_model"

    synfiles:
        files:
            - "scripts/syn_systolic_controller.tcl"
        file_type: tclSource
        depend:
            - "u337mg032:ece337:synfiles"

targets:
    default: &default
        filesets:
            - rtl
        toplevel: systolic_controller

    sim: &sim
        <<: *default
        default_tool: verilator
        filesets_append:
            - tb
        toplevel: tb_systolic_controller
        tools:
            modelsim:
                vsim_options:
                    - -vopt
                    - -voptargs='+acc'
                    - -t ps
                    - -do "source waves.tcl ; load_wave waves/systolic_controller.do"
                    - -onfinish stop
                    - -do "set PrefSource(OpenOnFinish) 0 ; set PrefMain(LinePrefix) \"\" ; set PrefMain(colorizeTranscript) 1"
                    - -coverage
                vlog_options:
                    - +cover
            verilator:
                verilator_options:
                    - --cc
                    - --trace
                    - --main
                    - --timing
                    - --coverage
                    - --timescale 1ns/10ps
                make_options:
                    - -j
            iverilog:
                timescale: "1ns/10ps"

    lint:
        <<: *default
        default_tool: verilator
        filesets_append:
            - tb
        tools:
            verilator:
                mode: lint-only
                verilator_options:
                    - --timing
                    - -Wall
                    - -Wno-TIMESCALEMOD

    syn:
        <<: *default
        filesets_append:
            - synfiles
        default_tool: design_compiler
        toplevel: systolic_controller
        tools:
            design_compiler:
                script_dir: "src/u337mg032_ece337_synfiles_0"
                dc_script: "synth.tcl"
                report_dir: "reports"
                target_library: "/home/ecegrid/a/ece337/summer24-refactor/tech/ami05/osu05_stdcells.db"
                libs: "/home/ecegrid/a/ece337/summer24-refactor/tech/ami05/osu05_stdcells.db dw_foundation.sldb"

    syn_sim:
        <<: *sim
        filesets:
            - synth
            - tb

