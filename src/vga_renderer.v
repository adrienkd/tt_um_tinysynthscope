module vga_renderer (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [9:0]  pix_x,
    input  wire [9:0]  pix_y,
    input  wire        display_on,
    input  wire [23:0] phase,      // phase au debut de chaque ligne
    input  wire [23:0] step,       // increment de phase par pixel
    input  wire [1:0]  waveform,
    input  wire        paused,
    output reg  [1:0]  R,
    output reg  [1:0]  G,
    output reg  [1:0]  B
);

    // ---------------------------------------------------------------
    // Accumulateur de phase : pas de multiplication par pixel
    // ---------------------------------------------------------------
    reg [23:0] cur_phase;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cur_phase <= 24'd0;
        else if (pix_x == 10'd799)       // fin de ligne -> recharge
            cur_phase <= phase;
        else
            cur_phase <= cur_phase + step;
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
        input [1:0] mode;

        reg [7:0] a;
        reg [7:0] b;
        reg signed [8:0] delta;
        reg signed [14:0] product;
        reg signed [8:0] adjustment;

        begin
            case (mode)
                2'd0: wave = p[23] ? 8'hFF : 8'h00;              // carre
                2'd1: wave = p[23] ? ~p[22:15] : p[22:15];       // triangle
                2'd2: wave = p[23:16];                           // dent de scie
                default: begin                                   // sinus interpole
                    a = sine_point(p[23:18]);
                    b = sine_point(p[23:18] + 6'd1);

                    delta = $signed({1'b0, b}) - $signed({1'b0, a});
                    product = delta * $signed({1'b0, p[17:12]});
                    adjustment = product >>> 6;

                    wave = a + adjustment[7:0];
                end
            endcase
        end
    endfunction

    // ---------------------------------------------------------------
    // Un seul calcul d'onde par pixel, resultat enregistre (pipeline)
    // ---------------------------------------------------------------
    wire [7:0] sample = wave(cur_phase, waveform);

    wire signed [8:0] centered = $signed({1'b0, sample}) - 9'sd128;
    wire signed [10:0] y_calc  = 11'sd240 - (centered >>> 1);

    reg [9:0] trace_y_r;
    reg [9:0] prev_y_r;

    always @(posedge clk) begin
        trace_y_r <= y_calc[9:0];
        prev_y_r  <= trace_y_r;
    end

    // en debut de ligne, pas de segment vers l'ancien pixel
    wire [9:0] trace_y    = trace_y_r;
    wire [9:0] previous_y = (pix_x < 10'd2) ? trace_y_r : prev_y_r;

    wire [9:0] line_top    = (trace_y < previous_y) ? trace_y : previous_y;
    wire [9:0] line_bottom = (trace_y > previous_y) ? trace_y : previous_y;

    wire waveform_pixel =
        (pix_y + 10'd1 >= line_top) &&
        (pix_y <= line_bottom + 10'd1);

    // ---------------------------------------------------------------
    // Couleurs
    // ---------------------------------------------------------------
    always @* begin
        R = 0;
        G = 0;
        B = 0;

        if (display_on) begin
            // Grille
            if ((pix_x[5:0] == 0) || (pix_y[5:0] == 0)) begin
                R = 0; G = 1; B = 1;
            end

            // Axe central
            if (pix_y == 10'd240) begin
                R = 1; G = 1; B = 1;
            end

            // Onde
            if (waveform_pixel) begin
                case (waveform)
                    2'd0: begin R=0; G=3; B=0; end
                    2'd1: begin R=0; G=3; B=3; end
                    2'd2: begin R=3; G=3; B=0; end
                    2'd3: begin R=3; G=0; B=3; end
                endcase
            end

            // Indicateur : rouge = pause, vert = audio actif
            if (pix_x < 10'd16 && pix_y < 10'd16) begin
                if (paused) begin R=3; G=0; B=0; end
                else        begin R=0; G=3; B=0; end
            end
        end
    end

endmodule