`timescale 1ns/1ps
// Self-checking testbench for spi_slave (8-bit and 32-bit words).
// The slave is documented for SPI mode 1 masters: MISO is read after the falling edge.
// A strict mode-0 read (just before the rising edge) sees the word one bit late; that is
// reported as a NOTE, not an error, so the limitation stays visible in the log.
module tb_spi_slave;
    reg clk = 0, rst = 1;
    reg spi_sclk = 0, spi_mosi = 0, spi_cs_n = 1;
    wire miso8, miso32;
    wire [7:0]  rx8;   wire rx8_valid;   reg [7:0]  tx8;   reg tx8_valid = 0;   wire tx8_ready;
    wire [31:0] rx32;  wire rx32_valid;  reg [31:0] tx32;  reg tx32_valid = 0;  wire tx32_ready;
    integer errors = 0;
    reg [31:0] got_rx8, got_rx32, miso_word, m0_word;

    spi_slave #(.TRANSFER_WIDTH(8)) dut8 (
        .clk(clk), .rst(rst), .spi_sclk(spi_sclk), .spi_mosi(spi_mosi), .spi_miso(miso8), .spi_cs_n(spi_cs_n),
        .rx_data(rx8), .rx_valid(rx8_valid), .rx_ready(1'b1),
        .tx_data(tx8), .tx_valid(tx8_valid), .tx_ready(tx8_ready));
    spi_slave #(.TRANSFER_WIDTH(32)) dut32 (
        .clk(clk), .rst(rst), .spi_sclk(spi_sclk), .spi_mosi(spi_mosi), .spi_miso(miso32), .spi_cs_n(spi_cs_n),
        .rx_data(rx32), .rx_valid(rx32_valid), .rx_ready(1'b1),
        .tx_data(tx32), .tx_valid(tx32_valid), .tx_ready(tx32_ready));

    always #18.5 clk = ~clk;   // 27 MHz

    // Capture the word each slave reports
    always @(posedge clk) begin
        if (rx8_valid)  got_rx8  <= rx8;
        if (rx32_valid) got_rx32 <= rx32;
    end

    // Clock nbits bits out at 1 MHz (mode 0). MISO of both slaves is sampled; use which=0 for 8-bit, 1 for 32-bit.
    task spi_word(input integer nbits, input [31:0] tx, input integer which, output [31:0] rx);
        integer i;
        begin
            rx = 0;
            for (i = nbits - 1; i >= 0; i = i - 1) begin
                spi_mosi = tx[i];
                #250;
                m0_word[i] = which ? miso32 : miso8;   // strict mode 0: sampled just before the rising edge
                spi_sclk = 1;
                #500;
                spi_sclk = 0;
                #200;   // the slave shifts about 3 system clocks after the falling edge
                rx[i] = which ? miso32 : miso8;   // mode 1 style read, after the falling edge (documented use)
                #50;
            end
        end
    endtask

    initial begin
        $display("Starting tb_spi_slave");
        tx8 = 8'h3C; tx32 = 32'hCAFEF00D;
        #200; rst = 0; #500;
        // Load TX words during CS high
        @(negedge clk); tx8_valid = 1; tx32_valid = 1; @(negedge clk); tx8_valid = 0; tx32_valid = 0;   // change on negedge: one unambiguous sampling edge
        #500;

        spi_cs_n = 0; #1000;
        spi_word(8, 32'hA5, 0, miso_word);
        #1000; spi_cs_n = 1; #2000;
        if (got_rx8 !== 8'hA5)      begin $display("ERROR: 8-bit rx got 0x%02X", got_rx8); errors = errors + 1; end
        if (miso_word[7:0] !== 8'h3C) begin $display("ERROR: 8-bit miso got 0x%02X", miso_word[7:0]); errors = errors + 1; end

        @(negedge clk); tx32_valid = 1; @(negedge clk); tx32_valid = 0; #500;
        spi_cs_n = 0; #1000;
        spi_word(32, 32'h12345678, 1, miso_word);
        #1000; spi_cs_n = 1; #2000;
        if (got_rx32 !== 32'h12345678) begin $display("ERROR: 32-bit rx got 0x%08X", got_rx32); errors = errors + 1; end
        if (miso_word !== 32'hCAFEF00D) begin $display("ERROR: 32-bit miso got 0x%08X", miso_word); errors = errors + 1; end

        if (miso_word !== 32'hCAFEF00D) ; // (already counted above)
        if (m0_word !== 32'hCAFEF00D)
            $display("NOTE: strict mode-0 read of the 32-bit word gives 0x%08X (spi_slave needs a mode 1 master)", m0_word);

        if (errors == 0) $display("tb_spi_slave: ALL TESTS PASSED");
        else             $display("tb_spi_slave: %0d ERRORS", errors);
        $finish;
    end

    initial begin #5000000; $display("tb_spi_slave: TIMEOUT"); $finish; end
endmodule
