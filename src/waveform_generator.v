module waveform_generator (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [23:0] phase_inc,
    input  wire [1:0]  waveform,
    output reg  [23:0] phase,
    output wire [7:0]  sample
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            phase <= 24'd0;
        else
            phase <= phase + phase_inc;
    end

    function [7:0] sine_point;
        input [5:0] index;
        begin
            case (index)
                0: sine_point=128;  1: sine_point=140;
                2: sine_point=152;  3: sine_point=165;
                4: sine_point=176;  5: sine_point=188;
                6: sine_point=198;  7: sine_point=208;
                8: sine_point=218;  9: sine_point=226;
                10: sine_point=234; 11: sine_point=240;
                12: sine_point=245; 13: sine_point=250;
                14: sine_point=253; 15: sine_point=254;
                16: sine_point=255; 17: sine_point=254;
                18: sine_point=253; 19: sine_point=250;
                20: sine_point=245; 21: sine_point=240;
                22: sine_point=234; 23: sine_point=226;
                24: sine_point=218; 25: sine_point=208;
                26: sine_point=198; 27: sine_point=188;
                28: sine_point=176; 29: sine_point=165;
                30: sine_point=152; 31: sine_point=140;
                32: sine_point=128; 33: sine_point=115;
                34: sine_point=103; 35: sine_point=90;
                36: sine_point=79;  37: sine_point=67;
                38: sine_point=57;  39: sine_point=47;
                40: sine_point=37;  41: sine_point=29;
                42: sine_point=21;  43: sine_point=15;
                44: sine_point=10;  45: sine_point=5;
                46: sine_point=2;   47: sine_point=1;
                48: sine_point=0;   49: sine_point=1;
                50: sine_point=2;   51: sine_point=5;
                52: sine_point=10;  53: sine_point=15;
                54: sine_point=21;  55: sine_point=29;
                56: sine_point=37;  57: sine_point=47;
                58: sine_point=57;  59: sine_point=67;
                60: sine_point=79;  61: sine_point=90;
                62: sine_point=103; 63: sine_point=115;
                default: sine_point=128;
            endcase
        end
    endfunction

    function [7:0] wave;
        input [23:0] p;
        input [1:0]  mode;
        begin
            case (mode)
                2'd0:    wave = p[23] ? 8'hFF : 8'h00;          // carre
                2'd1:    wave = p[23] ? ~p[22:15] : p[22:15];   // triangle
                2'd2:    wave = p[23:16];                       // dent de scie
                default: wave = sine_point(p[23:18]);           // sinus 64 points
            endcase
        end
    endfunction

    assign sample = wave(phase, waveform);

endmodule