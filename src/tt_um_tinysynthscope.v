module tt_um_tinysynthscope (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);

    // ---------------------------------------------------------------
    // Gamepad
    // ---------------------------------------------------------------
    wire btn_b, btn_y, btn_select, btn_start;
    wire btn_up, btn_down, btn_left, btn_right;
    wire btn_a, btn_x, btn_l, btn_r;
    wire pad_present;

    gamepad_pmod_single gamepad (
        .rst_n(rst_n),
        .clk(clk),
        .pmod_data(ui_in[6]),
        .pmod_clk(ui_in[5]),
        .pmod_latch(ui_in[4]),
        .b(btn_b),
        .y(btn_y),
        .select(btn_select),
        .start(btn_start),
        .up(btn_up),
        .down(btn_down),
        .left(btn_left),
        .right(btn_right),
        .a(btn_a),
        .x(btn_x),
        .l(btn_l),
        .r(btn_r),
        .is_present(pad_present)
    );

    // ---------------------------------------------------------------
    // VGA timing (declare en premier : frame_tick est utilise plus bas)
    // ---------------------------------------------------------------
    wire hsync;
    wire vsync;
    wire display_on;
    wire [9:0] hpos;
    wire [9:0] vpos;

    hvsync_generator vga_timing (
        .clk(clk),
        .reset(~rst_n),
        .hsync(hsync),
        .vsync(vsync),
        .display_on(display_on),
        .hpos(hpos),
        .vpos(vpos)
    );

    wire frame_tick = (hpos == 10'd0) && (vpos == 10'd0);

    // ---------------------------------------------------------------
    // Controles
    // ---------------------------------------------------------------
    localparam [23:0] PHASE_MIN = 24'd32;
    localparam [23:0] PHASE_MAX = 24'd12000;   // ~17.9 kHz a 25 MHz

    reg [1:0]  waveform;
    reg [23:0] phase_inc;
    reg        paused;
    reg [5:0]  hold_cnt;

    reg [7:0] buttons_previous;

    // index: 7=start 6=y 5=x 4=b 3=a 2=right 1=left 0=select
    wire [7:0] buttons = {
        btn_start, btn_y, btn_x, btn_b,
        btn_a, btn_right, btn_left, btn_select
    };

    wire right_now = buttons[2];
    wire left_now  = buttons[1];

    // exactement un des deux boutons enfonce
    wire freq_held  = right_now ^ left_now;
    wire freq_press = freq_held &&
                      ((right_now & ~buttons_previous[2]) |
                       (left_now  & ~buttons_previous[1]));

    // appui initial, puis repetition apres ~0.5 s (toutes les 6 images)
    wire freq_step = freq_press |
                     (freq_held & frame_tick & (hold_cnt >= 6'd30));

    // pas proportionnel (~6 %), minimum 1
    wire [23:0] freq_delta = {4'b0, phase_inc[23:4]} + 24'd1;

    wire [23:0] phase_inc_up   = phase_inc + freq_delta;
    wire [23:0] phase_inc_down = phase_inc - freq_delta;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            waveform         <= 2'd3;
            phase_inc        <= 24'd293;
            paused           <= 1'b1;      // demarre en pause : Start lance l'audio
            hold_cnt         <= 6'd0;
            buttons_previous <= 8'd0;
        end else begin
            buttons_previous <= buttons;

            // A = square, B = triangle, X = sawtooth, Y = sine
            if (buttons[3] && !buttons_previous[3]) waveform <= 2'd0;
            if (buttons[4] && !buttons_previous[4]) waveform <= 2'd1;
            if (buttons[5] && !buttons_previous[5]) waveform <= 2'd2;
            if (buttons[6] && !buttons_previous[6]) waveform <= 2'd3;

            // Start = pause / reprise
            if (buttons[7] && !buttons_previous[7])
                paused <= !paused;

            // Compteur de maintien
            if (!freq_held || freq_press)
                hold_cnt <= 6'd0;
            else if (frame_tick)
                hold_cnt <= (hold_cnt >= 6'd30) ? 6'd24 : hold_cnt + 6'd1;

            // Droite = frequence +, Gauche = frequence -
            if (freq_step) begin
                if (right_now) begin
                    if (phase_inc_up <= PHASE_MAX)
                        phase_inc <= phase_inc_up;
                end else begin
                    if (phase_inc >= (PHASE_MIN + freq_delta))
                        phase_inc <= phase_inc_down;
                end
            end
        end
    end

    // ---------------------------------------------------------------
    // Audio
    // ---------------------------------------------------------------
    wire [23:0] phase;
    wire [7:0]  audio_sample;
    wire        audio_signal;

    waveform_generator oscillator (
        .clk(clk),
        .rst_n(rst_n),
        .phase_inc(phase_inc),
        .waveform(waveform),
        .phase(phase),
        .sample(audio_sample)
    );

    audio_pwm pwm (
        .clk(clk),
        .rst_n(rst_n),
        .sample(audio_sample),
        .enable(!paused),
        .audio_out(audio_signal)
    );

    // Audio Pmod sur uio_out[7]
    assign uio_out = {audio_signal, 7'b0};
    assign uio_oe  = 8'b10000000;

    // ---------------------------------------------------------------
    // Affichage : phase de depart de l'image + pas par pixel
    // ---------------------------------------------------------------
    reg [23:0] display_phase;
    reg [23:0] display_step;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            display_phase <= 24'd0;
            display_step  <= 24'd65632;
        end else begin
            // defilement : 1/16 de cycle par image
            if (frame_tick)
                display_phase <= display_phase + 24'h100000;

            // phase_inc * 224 : 293 -> ~256 pixels par cycle
            display_step <= {phase_inc[15:0], 8'b0} - {phase_inc[18:0], 5'b0};
        end
    end

    wire [1:0] R;
    wire [1:0] G;
    wire [1:0] B;

    vga_renderer renderer (
        .clk(clk),
        .rst_n(rst_n),
        .pix_x(hpos),
        .pix_y(vpos),
        .display_on(display_on),
        .phase(display_phase),
        .step(display_step),
        .waveform(waveform),
        .paused(paused),
        .R(R),
        .G(G),
        .B(B)
    );

    // Mapping Pmod VGA
    assign uo_out = {
        hsync,
        B[0], G[0], R[0],
        vsync,
        B[1], G[1], R[1]
    };

    // Signaux inutilises
    wire unused;
    assign unused = &{ena, ui_in[7], uio_in, btn_up, btn_down,
                      btn_l, btn_r, btn_select, pad_present,
                      phase[0]};

endmodule