`define ULA_OPS \
    /operações aritméticas e lógicas/\
    localparam ADD = 4'd0;\
    localparam SUB = 4'd1;\
    localparam SLL = 4'd2;\
    localparam SLT = 4'd3;\
    localparam SLTU = 4'd4;\
    localparam XOR = 4'd5;\
    localparam SRL = 4'd6;\
    localparam SRA = 4'd7;\
    localparam OR = 4'd8;\
    localparam AND = 4'd9;\
    /desvios condicionais/\
    localparam BEQ = 4'd10;\
    localparam BNE = 4'd11;\
    localparam BGE = 4'd12;\
    localparam BGEU = 4'd13;\
    localparam MAC = 4'd14;\
    localparam CMOV = 4'd15;//NÃO TESTADO

module PC #(parameter WIDTH = 32) (
    input clk, rst,
    input [WIDTH-1:0] proxima_instrucao,
    output reg[WIDTH-1:0] endereco_instrucao
);

    always@(posedge clk) begin
        if (rst) endereco_instrucao <= 32'b0;
        else endereco_instrucao <= proxima_instrucao;
    end

endmodule

module ULA_add #(parameter WIDTH = 32)(
    input [WIDTH-1:0] a, b,
    output reg [WIDTH-1:0] out
);

    always@(*) begin
        out = a + b;
    end

endmodule

module ULA #(parameter WIDTH = 32)(
    input [WIDTH-1:0] ua, ub, urd,
    input [3:0] ula_op,
    output reg signed [WIDTH-1:0] out
);
    `ULA_OPS

    wire signed [WIDTH-1:0] sa, sb, rd;
    assign sa = ua;
    assign sb = ub;    
    assign rd = urd;

    always@(*) begin
        case (ula_op)
            ADD: out = sa + sb;
            SUB: out = sa - sb;
            SLL: out = ua << ub[4:0];
            SLT: out =  sa < sb;
            SLTU: out = ua < ub;
            XOR: out = ua ^ ub;
            SRL: out = ua >> ub[4:0]; 
            SRA: out = sa >>> sb[4:0]; 
            OR: out = ua | ub;
            AND: out = ua & ub;
            BEQ: out = ua == ub;
            BNE: out = ua != ub;
            BGE: out = sa >= sb;
            BGEU: out = ua >= ub;
            MAC: out = rd + (sa * sb);
            CMOV: out = (sb) ? rd : sa; //NÃO TESTADO
            default: out = {WIDTH{1'b0}};
        endcase
    end
endmodule

module MUX (
    input sel,
    input [31:0] a, b,
    output [31:0] out
);

    assign out = (!sel) ? a : b;

endmodule

module banco_registradores #(parameter WIDTH_SEL = 5, WIDTH = 32, QUANT_REGS = 32) (
    input clk, write_regs,
    input [WIDTH_SEL-1:0] rs1, rs2, rd,
    input [WIDTH-1:0] write_data,
    output reg [WIDTH-1:0] out_rs1, out_rs2, out_rd
);

    reg [WIDTH-1:0] registradores [0:QUANT_REGS-1];

    initial registradores[0] = 32'b0;

    always @(*) begin
        out_rs1 = (|rs1) ? registradores[rs1] : 32'b0;
        out_rs2 = (|rs2) ? registradores[rs2] : 32'b0;
        out_rd = (|rd) ? registradores[rd] : 32'b0;
    end

    always@(posedge clk) begin
        if (write_regs && rd != 0) registradores[rd] <= write_data;
    end
endmodule

module memoria_instrucao #(parameter WIDTH = 32) (
    input write, clk, 
    input [7:0] write_pos,
    input [WIDTH-1:0] write_data, endereco, 
    output reg [WIDTH-1:0] out
);
    reg [WIDTH-1:0] instrucoes [0:255];

    always @(*) begin
        out = instrucoes[endereco[9:2]];
    end

    always @(posedge clk) begin
        if (write) instrucoes[write_pos] <= write_data;
    end
endmodule

module gerador_imediato #(parameter WIDTH = 32) (
    input [WIDTH-1:0] instrucao,
    output reg [WIDTH-1:0] im_out
);
    //Tipos de operações
    localparam I = 7'b00?0011;
    localparam S = 7'b0100011;
    localparam B = 7'b1100011;

    wire [6:0] opcode = instrucao[6:0];

    always@(*) begin
        casez (opcode)
            I: im_out = {{20{instrucao[31]}}, instrucao[31:20]};
            S: im_out = {{20{instrucao[31]}}, instrucao[31:25], instrucao[11:7]};
          	B: im_out = {{21{instrucao[31]}}, instrucao[7], instrucao[30:25], instrucao[11:8]} << 2;
            default: im_out = 32'b0;
        endcase
    end
endmodule

module unidade_controle #(parameter WIDTH = 32) (
    input [WIDTH-1:0] instrucao,
    output reg [3:0] ula_op, 
    output reg ula_src, reg_write, pc_src, mem_write, mem_read, mem_to_reg
);
    `ULA_OPS

    //Tipos de operações
    localparam R = 7'b0110011;
    localparam I = 7'b0010011;
    localparam LW = 7'b0000011;
    localparam SW = 7'b0100011;
    localparam B = 7'b1100011;

    wire [6:0] opcode = instrucao[6:0];
    wire [2:0] funct3 = instrucao[14:12];
    wire [6:0] funct7 = instrucao[31:25];

    always @(*) begin
        {ula_op, ula_src, reg_write, pc_src, mem_write, mem_read, mem_to_reg} = 10'b0;

        case (opcode)
            R: begin
                {ula_src, reg_write, pc_src, mem_write, mem_read, mem_to_reg} = 6'b010000;
                case (funct3)
                    3'd0: begin
                        case (funct7)
                            7'b0: ula_op = ADD;
                            7'd32: ula_op = SUB; 
                            7'd16: ula_op = MAC;
                            7'd64: ula_op = CMOV; //NÃO TESTADO
                        endcase
                    end
                    3'd1: ula_op = SLL;
                    3'd2: ula_op = SLT;
                    3'd3: ula_op = SLTU;
                    3'd4: ula_op = XOR;
                    3'd5: begin
                        case (funct7)
                            7'b0: ula_op = SRL;
                            7'd32: ula_op = SRA; 
                        endcase
                    end
                    3'd6: ula_op = OR;
                    3'd7: ula_op = AND;
                endcase 
            end
            I: begin
                {ula_src, reg_write, pc_src, mem_write, mem_read, mem_to_reg} = 6'b110000;
                case (funct3)
                    3'd0: ula_op = ADD;
                    3'd1: ula_op = SLL;
                    3'd2: ula_op = SLT;
                    3'd3: ula_op = SLTU;
                    3'd4: ula_op = XOR;
                    3'd5: ula_op = (instrucao[30]) ? SRA : SRL;
                    3'd6: ula_op = OR;
                    3'd7: ula_op = AND;
                endcase
            end
            LW: begin
                {ula_src, reg_write, pc_src, mem_write, mem_read, mem_to_reg} = 6'b110011;
                ula_op = ADD;
            end
            SW: begin
                {ula_src, reg_write, pc_src, mem_write, mem_read, mem_to_reg} = 6'b100100;
                ula_op = ADD;
            end
            B: begin 
                {ula_src, reg_write, pc_src, mem_write, mem_read, mem_to_reg} = 6'b001000;
                case (funct3) 
                    3'd0: ula_op = BEQ;
                    3'd1: ula_op = BNE;
                    3'd4: ula_op = SLT;
                    3'd5: ula_op = BGE;
                    3'd6: ula_op = SLTU;
                    3'd7: ula_op = BGEU;
                endcase
            end
        endcase
    end
endmodule

module RAM #(parameter WIDTH = 32, WIDTH_MEMORY = 64) (
  input clk, mem_write, mem_read,
  input [2:0] funct3,
  input [WIDTH-1:0] endereco, data_in,
  output wire [WIDTH-1:0] data_out,
);

  reg [7:0] enderecos_memoria [0:WIDTH_MEMORY-1];

  // SINAIS AUXILIARES DE LEITURA
  wire [WIDTH-1:0] leitura_pos [0:WIDTH_MEMORY-1];
  wire [WIDTH-1:0] leitura_acumulada [0:WIDTH_MEMORY];

  assign leitura_acumulada[0] = {WIDTH{1'b0}};

  genvar j;
  generate
    for (j = 0; j < WIDTH_MEMORY; j = j + 1) begin : leitura_memoria

      localparam [WIDTH-1:0] POS = j;

      // LEITURA
      if (j <= WIDTH_MEMORY - 4) begin : leitura_word

        assign leitura_pos[j] =
          (mem_read && endereco == POS) ?
          (
            funct3 == 3'd0 ?
            {{WIDTH-8{enderecos_memoria[j][7]}},
             enderecos_memoria[j]} :

            funct3 == 3'd1 ?
            {{WIDTH-16{enderecos_memoria[j+1][7]}},
             enderecos_memoria[j+1],
             enderecos_memoria[j]} :

            funct3 == 3'd2 ?
            {enderecos_memoria[j+3],
             enderecos_memoria[j+2],
             enderecos_memoria[j+1],
             enderecos_memoria[j]} :

            funct3 == 3'd4 ?
            { {WIDTH-8{1'b0}}, enderecos_memoria[j]} :

            funct3 == 3'd5 ?
            {{WIDTH-16{1'b0}},
             enderecos_memoria[j+1],
             enderecos_memoria[j]} :

            {WIDTH{1'b0}}
          ) : {WIDTH{1'b0}};

      end
      else if (j <= WIDTH_MEMORY - 2) begin : leitura_half

        assign leitura_pos[j] =
          (mem_read && endereco == POS) ?
          (
            funct3 == 3'd0 ?
            {{WIDTH-8{enderecos_memoria[j][7]}},
             enderecos_memoria[j]} :

            funct3 == 3'd1 ?
            {{WIDTH-16{enderecos_memoria[j+1][7]}},
             enderecos_memoria[j+1],
             enderecos_memoria[j]} :

            funct3 == 3'd4 ?
            {{WIDTH-8{1'b0}}, enderecos_memoria[j]} :

            funct3 == 3'd5 ?
            {{WIDTH-16{1'b0}},
             enderecos_memoria[j+1],
             enderecos_memoria[j]} :

            {WIDTH{1'b0}}
          ) : {WIDTH{1'b0}};

      end
      else begin : leitura_byte

        assign leitura_pos[j] =
          (mem_read && endereco == POS) ?
          (
            funct3 == 3'd0 ?
            {{WIDTH-8{enderecos_memoria[j][7]}},
             enderecos_memoria[j]} :

            funct3 == 3'd4 ?
            {{WIDTH-8{1'b0}}, enderecos_memoria[j]} :

            {WIDTH{1'b0}}
          ) : {WIDTH{1'b0}};

      end

      // COMBINAÇÃO DA LEITURA
      assign leitura_acumulada[j+1] =
        leitura_acumulada[j] | leitura_pos[j];
    end
  endgenerate

  assign data_out = leitura_acumulada[WIDTH_MEMORY];

  // ESCRITA
  genvar i;
  generate
    for (i = 0; i < WIDTH_MEMORY; i = i + 1) begin : escrita_memoria

      localparam [WIDTH-1:0] POS = i;

      always @(posedge clk) begin
        if (mem_write) begin
          case (funct3)

            // SB
            3'd0: begin
              if (endereco == POS)
                enderecos_memoria[i] <= data_in[7:0];
            end

            // SH
            3'd1: begin
              if (endereco <= WIDTH_MEMORY - 2 &&
                              endereco == POS)
                enderecos_memoria[i] <= data_in[7:0];

              if (i >= 1 &&
                  endereco <= WIDTH_MEMORY - 2 &&
                              endereco == POS - 1)
                enderecos_memoria[i] <= data_in[15:8];
            end

            // SW
            3'd2: begin
              if (endereco <= WIDTH_MEMORY - 4 &&
                              endereco == POS)
                enderecos_memoria[i] <= data_in[7:0];

              if (i >= 1 &&
                  endereco <= WIDTH_MEMORY - 4 &&
                              endereco == POS - 1)
                enderecos_memoria[i] <= data_in[15:8];

              if (i >= 2 &&
                  endereco <= WIDTH_MEMORY - 4 &&
                              endereco == POS - 2)
                enderecos_memoria[i] <= data_in[23:16];

              if (i >= 3 &&
                  endereco <= WIDTH_MEMORY - 4 &&
                              endereco == POS - 3)
                enderecos_memoria[i] <= data_in[31:24];
            end

          endcase
        end
      end
    end
  endgenerate
endmodule

module processador #(parameter WIDTH = 32) (
    input clk, rst, write_MI,
    input [7:0] MI_write_pos,
    input [WIDTH-1:0] MI_write_data,
    output signed [WIDTH-1:0] out
);
    wire pc_src, ula_src, reg_write, sel_mux_pc_out, mem_write, mem_read, mem_to_reg;
    wire [3:0] ula_op;
    wire [WIDTH-1:0] proxima_instrucao, mux_pc_out, mux_ula_out, salto_branch, endereco_instrucao, MI_out, GI_out, out_rs1, out_rs2, out_rd, reg_write_data, RAM_out, ula_out;

    assign salto_branch = GI_out;
    assign reg_write_data = out;

    PC pc(
        .clk(clk),
        .rst(rst),
        .proxima_instrucao(proxima_instrucao),
        .endereco_instrucao(endereco_instrucao)
    );
    
    and sel_mux_pc (sel_mux_pc_out, pc_src, ula_out[0]);

    MUX mux_pc(
        .sel(sel_mux_pc_out),
        .a({{WIDTH - 3{1'b0}}, 3'd4}),
        .b(salto_branch),
        .out(mux_pc_out)
    );

    ULA_add ula_add(
        .a(endereco_instrucao),
        .b(mux_pc_out),
        .out(proxima_instrucao)
    );

    memoria_instrucao mi(
        .clk(clk),
        .write(write_MI),
        .write_pos(MI_write_pos),
        .write_data(MI_write_data),
        .endereco(endereco_instrucao),
        .out(MI_out)
    );

    banco_registradores br(
        .clk(clk),
        .write_regs(reg_write),
        .rs1(MI_out[19:15]),
        .rs2(MI_out[24:20]),
        .rd(MI_out[11:7]),
        .write_data(reg_write_data),
        .out_rs1(out_rs1),
        .out_rs2(out_rs2),
        .out_rd(out_rd)
    );

    unidade_controle uc(
        .instrucao(MI_out),
        .ula_op(ula_op),
        .ula_src(ula_src),
        .reg_write(reg_write),
        .pc_src(pc_src),
        .mem_write(mem_write),
        .mem_read(mem_read),
        .mem_to_reg(mem_to_reg)
    );

    gerador_imediato gi(
        .instrucao(MI_out),
        .im_out(GI_out)
    );

    MUX mux_ula(
        .sel(ula_src),
        .a(out_rs2),
        .b(GI_out),
        .out(mux_ula_out)
    );

    ULA ula(
        .ua(out_rs1),
        .ub(mux_ula_out),
        .urd(out_rd),
        .ula_op(ula_op),
        .out(ula_out)
    );

    RAM memoria(
      	.clk(clk),
        .mem_write(mem_write),
        .mem_read(mem_read),
        .funct3(MI_out[14:12]),
        .endereco(ula_out),
        .data_in(out_rs2),
        .data_out(RAM_out)
    );

    MUX final_out(
        .sel(mem_to_reg),
        .a(ula_out),
        .b(RAM_out),
        .out(out)
    );

endmodule

/*
00000000000100000000000010010011 rs1 = 1 + rs0 = 1
00000000001100000000000100010011 rs2 = 3 + rs0 = 3
00000000000100010000000110110011 rs3 = rs2 + rs1 = 4
01000000000100010000001000110011 rs4 = rs2 - rs1 = 2
01000000001000001000001000110011 rs4 = rs1 - rs2 = 4294967294 (-2) 
00000000000100010001000110110011 rs3 = rs2 << rs1 = 6
11111111111100010010000110010011 rs3 = rs2 < -1 = 0
11111111111100010011000110010011 rs3 = rs2 < 4294967295 (-1) = 1
00000000000100010100000110110011 rs3 = rs2 ^ rs1 = 2
00000000000100100101000110010011 rs3 = rs4 >> 1 = 2147483647
01000000000100100101000110010011 rs3 = rs4 >>> 1 = 4294967295 (-1)
00000000000100010110000110110011 rs3 = rs2 | rs1 = 3
00000000000100010111000110110011 rs3 = rs2 & rs1 = 1

operação MAC
00000000001000000000000010010011 rs1 = 2 + rs0 = 2
00000000001100000000000100010011 rs2 = 3 + rs0 = 3
00000000000000000000000110010011 rs3 = 0 + rs0 = 0
00100000000100010000000110110011 rs3 = rs3 + (rs2 * rs1) = 6
00100000000100010000000110110011 rs3 = rs3 + (rs2 * rs1) = 12

operações de branch
00000000000100000000000010010011 rs1 = 1 + rs0 = 1; pos 0
00000000001100000000000100010011 rs2 = 3 + rs0 = 3; pos 1
00000000001000001000001001100011 rd = rs1 == rs2 = 0; pos 2
00000000001000001001001001100011 rd = rs1 != rs2 = 1; pc = pos + 2; pos 3
00000000001000001100001101100011 rd = rs1 < rs2 = 1 pc = pos + 3 se rs1 < rs2; pos 5
00000000001000001101000111100011 rd = rs1 > rs2 = 0; pos 8


teste operações de store e load
10111000000100000000000100010011 rs2 = 2945
00000000000000000000000010010011 rs1 = 0
00000000001000001000000000100011 mem[rs1] = rs2 1 B
00000000001000001001000000100011 mem[rs1] = rs2 2 B
00000000001000001010000000100011 mem[rs1] = rs2 4 B
00000000000000001000000110000011 rs3 = mem[rs1] 1 B EX
00000000000000001001000110000011 rs3 = mem[rs1] 2 B EX
00000000000000001010000110000011 rs3 = mem[rs1] 4 B EX
00000000000000001100000110000011 rs3 = mem[rs1] 1 B
00000000000000001101000110000011 rs3 = mem[rs1] 2 B
*/

// module RAM #(parameter WIDTH = 32, WIDTH_MEMORY = 64) (
//     input clk, mem_write, mem_read,
//   	input [2:0] funct3,
//   	input [WIDTH-1:0] endereco, data_in,
//   	output reg [WIDTH-1:0] data_out
// );
//     reg [7:0] enderecos_memoria[0:WIDTH_MEMORY-1];

//     always @(*) begin
//         data_out = {WIDTH{1'b0}};
//         if (mem_read) begin
//             case (funct3) 
//                 3'd0: {data_out[7:0], data_out[31:8]} = {enderecos_memoria[endereco], {24{enderecos_memoria[endereco][7]}}};
//                 3'd1: if (endereco <= WIDTH_MEMORY - 2) {data_out[15:0], data_out[31:16]} = {{enderecos_memoria[endereco], enderecos_memoria[endereco + 1]}, {16     {enderecos_memoria[endereco + 1][7]}}};
//                 3'd2: if (endereco <= WIDTH_MEMORY - 4) data_out = {enderecos_memoria[endereco + 3], enderecos_memoria[endereco + 2], enderecos_memoria[endereco + 1], enderecos_memoria[endereco]};
//                 3'd4: {data_out[7:0], data_out[31:8]} = {enderecos_memoria[endereco], {24{1'b0}}};
//                 3'd5: if (endereco <= WIDTH_MEMORY - 2) {data_out[15:0], data_out[31:16]} = {{enderecos_memoria[endereco], enderecos_memoria[endereco + 1]}, {16{1'b0}}};
//             endcase
//         end
//     end

//     always @(posedge clk) begin
//       if (mem_write) begin
//             case (funct3)
//                 3'd0: enderecos_memoria[endereco] <= data_in[7:0];
//                 3'd1: begin 
//                     if (endereco <= WIDTH_MEMORY - 2) begin
//                         enderecos_memoria[endereco] <= data_in[7:0];
//                         enderecos_memoria[endereco + 1] <= data_in[15:8];
//                     end
//                 end
//                 3'd2: begin
//                     if (endereco <= WIDTH_MEMORY - 4) begin
//                         enderecos_memoria[endereco] <= data_in[7:0];
//                         enderecos_memoria[endereco + 1] <= data_in[15:8];
//                         enderecos_memoria[endereco + 2] <= data_in[23:16];
//                         enderecos_memoria[endereco + 3] <= data_in[31:24];
//                     end
//                 end
//             endcase
//         end
//     end

// endmodule