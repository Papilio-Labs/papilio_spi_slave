`timescale 1ns/1ps
// Self-checking testbench for simple_spi_wb_bridge (8-bit data, 16-bit address).
// Protocol: [CMD][ADDR_HI][ADDR_LO][DATA], CMD 0x00 = read, 0x01 = write. SPI mode 0.
module tb_spi_wb_bridge;
    reg clk = 0;
    reg rst = 1;
    reg spi_sclk = 0, spi_mosi = 0, spi_cs_n = 1;
    wire spi_miso;

    wire [15:0] wb_adr;
    wire [7:0]  wb_dat_m2s;
    reg  [7:0]  wb_dat_s2m;
    wire        wb_we, wb_cyc, wb_stb;
    reg         wb_ack;

    integer errors = 0;
    reg [7:0] rd;

    simple_spi_wb_bridge dut (
        .clk(clk), .rst(rst),
        .spi_sclk(spi_sclk), .spi_mosi(spi_mosi), .spi_miso(spi_miso), .spi_cs_n(spi_cs_n),
        .wb_adr_o(wb_adr), .wb_dat_o(wb_dat_m2s), .wb_dat_i(wb_dat_s2m),
        .wb_we_o(wb_we), .wb_cyc_o(wb_cyc), .wb_stb_o(wb_stb), .wb_ack_i(wb_ack)
    );

    always #18.5 clk = ~clk;   // 27 MHz

    // Wishbone slave model: 256 bytes, one-cycle ack
    reg [7:0] mem [0:255];
    integer k;
    initial for (k = 0; k < 256; k = k + 1) mem[k] = 8'h00;
    always @(posedge clk) begin
        wb_ack <= 1'b0;
        if (wb_cyc && wb_stb && !wb_ack) begin
            wb_ack <= 1'b1;
            if (wb_we) mem[wb_adr[7:0]] <= wb_dat_m2s;
            else       wb_dat_s2m <= mem[wb_adr[7:0]];
        end
    end

    // SPI mode 0 byte transfer, 1 MHz. Returns the byte sampled on MISO.
    task spi_byte(input [7:0] tx, output [7:0] rx);
        integer i;
        begin
            for (i = 7; i >= 0; i = i - 1) begin
                spi_mosi = tx[i];
                #250;
                rx[i] = spi_miso;     // sampled just before the rising edge
                spi_sclk = 1;
                #500;
                spi_sclk = 0;
                #250;
            end
        end
    endtask

    task spi_write(input [15:0] a, input [7:0] d);
        reg [7:0] dummy;
        begin
            spi_cs_n = 0; #1000;
            spi_byte(8'h01, dummy);
            spi_byte(a[15:8], dummy);
            spi_byte(a[7:0], dummy);
            spi_byte(d, dummy);
            #1000; spi_cs_n = 1; #2000;
        end
    endtask

    task spi_read(input [15:0] a, output [7:0] d);
        reg [7:0] dummy;
        begin
            spi_cs_n = 0; #1000;
            spi_byte(8'h00, dummy);
            spi_byte(a[15:8], dummy);
            spi_byte(a[7:0], dummy);
            #2000;                     // allow the Wishbone read to complete
            spi_byte(8'h00, d);
            #1000; spi_cs_n = 1; #2000;
        end
    endtask

    initial begin
        $display("Starting tb_spi_wb_bridge");
        wb_ack = 0; wb_dat_s2m = 0;
        #200; rst = 0; #500;

        spi_write(16'h0003, 8'hA5);
        if (mem[3] !== 8'hA5) begin $display("ERROR: write 0x0003 -> mem=0x%02X", mem[3]); errors = errors + 1; end

        spi_write(16'h0010, 8'h3C);
        spi_write(16'hFF07, 8'h5A);   // high address byte ignored by this slave model, checks the full 16-bit address is sent
        if (mem[16] !== 8'h3C) begin $display("ERROR: write 0x0010 -> mem=0x%02X", mem[16]); errors = errors + 1; end
        if (mem[7] !== 8'h5A)  begin $display("ERROR: write 0xFF07 -> mem=0x%02X", mem[7]);  errors = errors + 1; end

        spi_read(16'h0003, rd);
        if (rd !== 8'hA5) begin $display("ERROR: read 0x0003 got 0x%02X", rd); errors = errors + 1; end
        spi_read(16'h0010, rd);
        if (rd !== 8'h3C) begin $display("ERROR: read 0x0010 got 0x%02X", rd); errors = errors + 1; end

        if (errors == 0) $display("tb_spi_wb_bridge: ALL TESTS PASSED");
        else             $display("tb_spi_wb_bridge: %0d ERRORS", errors);
        $finish;
    end

    initial begin #5000000; $display("tb_spi_wb_bridge: TIMEOUT"); $finish; end
endmodule
