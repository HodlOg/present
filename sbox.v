module sbox(
    input  [3:0] in,
    output [3:0] out
);
    assign out = (in == 4'h0) ? 4'hC :
                 (in == 4'h1) ? 4'h5 :
                 (in == 4'h2) ? 4'h6 :
                 (in == 4'h3) ? 4'hB :
                 (in == 4'h4) ? 4'h9 :
                 (in == 4'h5) ? 4'h0 :
                 (in == 4'h6) ? 4'hA :
                 (in == 4'h7) ? 4'hD :
                 (in == 4'h8) ? 4'h3 :
                 (in == 4'h9) ? 4'hE :
                 (in == 4'hA) ? 4'hF :
                 (in == 4'hB) ? 4'h8 :
                 (in == 4'hC) ? 4'h4 :
                 (in == 4'hD) ? 4'h7 :
                 (in == 4'hE) ? 4'h1 :
                 4'h2;
endmodule