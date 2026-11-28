
module audio_pwm (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] sample,
    input  wire       enable,
    output wire       audio_out
);

    reg [7:0] pwm_counter;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            pwm_counter <= 8'd0;
        else
            pwm_counter <= pwm_counter + 1'b1;
    end

    assign audio_out = enable && (sample > pwm_counter);

endmodule
