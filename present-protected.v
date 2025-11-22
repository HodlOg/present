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

    // LFSR for S-box shuffling
    reg [7:0]  lfsr_state;

    wire [63:0] k_round = key_reg[79:16];
    wire [63:0] state_xor_k = state_reg ^ k_round;

    // shuffling wires
    wire [63:0] shuffled_sbox_inputs;
    wire [63:0] shuffled_sbox_outputs;
    wire [63:0] sbox_out; // original sbox_out wire, assigned by un-shuffler

    // pair-wise swap based on LFSR
    genvar i_shuf;
    generate
        for (i_shuf = 0; i_shuf < 8; i_shuf = i_shuf + 1) begin : input_shuffle_pair
            localparam NIBBLE_A_IDX = 2*i_shuf;
            localparam NIBBLE_B_IDX = 2*i_shuf + 1;
            assign shuffled_sbox_inputs[4*NIBBLE_A_IDX+3 : 4*NIBBLE_A_IDX] = lfsr_state[i_shuf] ? state_xor_k[4*NIBBLE_B_IDX+3 : 4*NIBBLE_B_IDX] : state_xor_k[4*NIBBLE_A_IDX+3 : 4*NIBBLE_A_IDX];
            assign shuffled_sbox_inputs[4*NIBBLE_B_IDX+3 : 4*NIBBLE_B_IDX] = lfsr_state[i_shuf] ? state_xor_k[4*NIBBLE_A_IDX+3 : 4*NIBBLE_A_IDX] : state_xor_k[4*NIBBLE_B_IDX+3 : 4*NIBBLE_B_IDX];
        end
    endgenerate

    genvar i_sbox;
    generate
        for (i_sbox = 0; i_sbox < 16; i_sbox = i_sbox + 1) begin : sbox_layer
            sbox u_sbox (.in(shuffled_sbox_inputs[4*i_sbox+3:4*i_sbox]), .out(shuffled_sbox_outputs[4*i_sbox+3:4*i_sbox]));
        end
    endgenerate

        // output un-shuffling
     genvar k_unshuf;
     generate
        for (k_unshuf = 0; k_unshuf < 8; k_unshuf = k_unshuf + 1) begin : output_unshuffle_pair
            localparam NIBBLE_A_IDX = 2*k_unshuf;
            localparam NIBBLE_B_IDX = 2*k_unshuf + 1;
            assign sbox_out[4*NIBBLE_A_IDX+3 : 4*NIBBLE_A_IDX] = lfsr_state[k_unshuf] ? shuffled_sbox_outputs[4*NIBBLE_B_IDX+3 : 4*NIBBLE_B_IDX] : shuffled_sbox_outputs[4*NIBBLE_A_IDX+3 : 4*NIBBLE_A_IDX];
            assign sbox_out[4*NIBBLE_B_IDX+3 : 4*NIBBLE_B_IDX] = lfsr_state[k_unshuf] ? shuffled_sbox_outputs[4*NIBBLE_A_IDX+3 : 4*NIBBLE_A_IDX] : shuffled_sbox_outputs[4*NIBBLE_B_IDX+3 : 4*NIBBLE_B_IDX];
        end
    endgenerate

    // P-layer (input is now the un-shuffled sbox_out)
    wire [63:0] p_out;
    genvar i_play;
    generate
        for (i_play = 0; i_play < 64; i_play = i_play + 1) begin : p_layer
            if (i_play == 63)
                assign p_out[63] = sbox_out[63];
            else
                assign p_out[(16*i_play) % 63] = sbox_out[i_play];
        end
    endgenerate

    wire [3:0] sbox_key_out;
    sbox u_sbox_key (.in(key_reg[18:15]), .out(sbox_key_out));

    always @ (posedge clk) begin
        if (!rst_n) begin
            current_state <= IDLE;
            state_reg <= 64'b0;
            key_reg <= 80'b0;
            round <= 5'b0;
            ciphertext_reg <= 64'b0;
            lfsr_state <= 8'hA3; // Initial non-zero seed for LFSR
        end else begin
             if (current_state == ENCRYPT && round < 31) begin
                 // based on x^8 + x^4 + x^3 + x^2 + 1
                 lfsr_state <= {(lfsr_state[7] ^ lfsr_state[3] ^ lfsr_state[2] ^ lfsr_state[1]), lfsr_state[7:1]};
             end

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
                    end else if (round == 31) begin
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