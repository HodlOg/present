`timescale 1ns/1ps

module tb_present();

    reg clk, rst_n, valid_in, ready_out;
    reg [63:0] plaintext_in;
    reg [79:0] key_in;
    wire ready_in, valid_out;
    wire [63:0] ciphertext_out;

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin
        rst_n = 0;
        #10 rst_n = 1;
    end

    // from Bogdanov's PRESENT paper
    initial begin
        #10;
        plaintext_in = 64'h0000000000000000;
        key_in = 80'h00000000000000000000;
        valid_in = 1;
        ready_out = 1;
        #10;
        valid_in = 0;
        wait(valid_out);
        $display("Test 1 Ciphertext: %h (Expected: 5579c1387b228445)", ciphertext_out);
        wait(ready_in);  // Ensure FSM returns to IDLE

        #20;
        plaintext_in = 64'h0000000000000000;
        key_in = 80'hFFFFFFFFFFFFFFFFFFFF;
        valid_in = 1;
        #10;
        valid_in = 0;
        wait(valid_out);
        $display("Test 2 Ciphertext: %h (Expected: e72c46c0f5945049)", ciphertext_out);
        wait(ready_in);

        #20;
        plaintext_in = 64'hFFFFFFFFFFFFFFFF;
        key_in = 80'h00000000000000000000;
        valid_in = 1;
        #10;
        valid_in = 0;
        wait(valid_out);
        $display("Test 3 Ciphertext: %h (Expected: a112ffc72f68417b)", ciphertext_out);
        wait(ready_in);

        #20;
        $finish;
    end

    present dut (
        .clk(clk),
        .rst_n(rst_n),
        .valid_in(valid_in),
        .ready_in(ready_in),
        .plaintext_in(plaintext_in),
        .key_in(key_in),
        .ready_out(ready_out),
        .valid_out(valid_out),
        .ciphertext_out(ciphertext_out)
    );

    initial begin
        $dumpfile("present-protected.vcd");
        $dumpvars(0, tb_present);
    end

endmodule