CAPI=2:
name: "u337mg032:ece337:sram64:1.0.0"
description: ""

filesets:
    rtl:
        files:
            - "source/float_pkg.sv"
            - "source/sram64.sv"
        file_type: systemVerilogSource
        depend:
            - "u337mg032:ece337:float_multiplication:1.0.0"
            - "ece337:course-lib:sram1024x32_wrapper"
    synth:
        depend:
            - "ece337:tech:AMI_05_LIB"
            - "u337mg032:ece337:sram64_syn"

    tb:
        files:
            - "testbench/tb_sram64.sv"
            - "waves/sram64.do": { file_type: user }
            - "waves/sram64.gtkw": { file_type: user }
        file_type: systemVerilogSource
        depend:
            - "u337mg032:ece337:questafiles"
            - "ece337:course-lib:ahb_model"

    synfiles:
        files:
            - "scripts/syn_sram64.tcl"
        file_type: tclSource
        depend:
            - "u337mg032:ece337:synfiles"

targets:
    default: &default
        filesets:
            - rtl
        toplevel: sram64

    sim: &sim
        <<: *default
        default_tool: verilator
        filesets_append:
            - tb
        toplevel: tb_sram64
        tools:
            modelsim:
                vsim_options:
                    - -vopt
                    - -voptargs='+acc'
                    - -t ps
                    - -do "source waves.tcl ; load_wave waves/sram64.do"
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
        toplevel: sram64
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

