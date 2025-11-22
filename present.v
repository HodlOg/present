module present(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        valid_in,
    output wire        ready_in,
    input  wire [63:0] plaintext_in,
    input  wire [79:0] key_in,
    input  wire        ready_out,
    output wire        valid_out,
    output wire [63:0] ciphertext_out
);

    localparam IDLE    = 2'b00;
    localparam ENCRYPT = 2'b01;
    localparam DONE    = 2'b10;

    reg [1:0]  current_state;
    reg [63:0] state_reg;
    reg [79:0] key_reg;
    reg [4:0]  round;
    reg [63:0] ciphertext_reg;

    wire [63:0] k_round = key_reg[79:16];
    wire [63:0] state_xor_k = state_reg ^ k_round;

    // S-box
    wire [63:0] sbox_out;
    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : sbox_layer
            sbox u_sbox (.in(state_xor_k[4*i+3:4*i]), .out(sbox_out[4*i+3:4*i]));
        end
    endgenerate

    // P-layer
    wire [63:0] p_out;
    generate
        for (i = 0; i < 64; i = i + 1) begin : p_layer
            if (i == 63)
                assign p_out[63] = sbox_out[63];
            else
                assign p_out[(16*i) % 63] = sbox_out[i];
        end
    endgenerate

    wire [3:0] sbox_key_out;
    sbox u_sbox_key (.in(key_reg[18:15]), .out(sbox_key_out));

    // FSM
    always @ (posedge clk) begin
        if (!rst_n) begin
            current_state <= IDLE;
            state_reg <= 64'b0;
            key_reg <= 80'b0;
            round <= 5'b0;
            ciphertext_reg <= 64'b0;
        end else begin
            case (current_state)
                IDLE: begin
                    if (valid_in) begin
                        state_reg <= plaintext_in;
                        key_reg <= key_in;
                        round <= 5'd0;  // start at 0
                        current_state <= ENCRYPT;
                    end
                end
                ENCRYPT: begin
                    if (round < 31) begin
                        state_reg <= p_out;  // key addition, S-box, P-layer
                        key_reg <= {sbox_key_out, key_reg[14:0], key_reg[79:39], 
                                    (key_reg[38:34] ^ (round + 5'd1)), key_reg[33:19]};
                        round <= round + 1;
                    end else if (round == 31) begin  // final key addition with K32
                        ciphertext_reg <= state_reg ^ key_reg[79:16];
                        current_state <= DONE;
                    end
                end
                DONE: begin
                    if (ready_out) begin
                        current_state <= IDLE;
                    end
                end
            endcase
        end
    end

    assign ready_in = (current_state == IDLE);
    assign valid_out = (current_state == DONE);
    assign ciphertext_out = ciphertext_reg;

endmodule