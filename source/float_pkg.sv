/* verilator lint_off DECLFILENAME */
/* verilator lint_off MODDUP */
package float_pkg;
typedef struct packed{
    logic[9:0] mantissa;
    logic[4:0] exponent;
    logic sign_bit;

}float16;
typedef struct packed {
    logic[2:0] mantissa;
    logic[3:0] exponent;
    logic sign_bit;

}float8;
endpackage 
