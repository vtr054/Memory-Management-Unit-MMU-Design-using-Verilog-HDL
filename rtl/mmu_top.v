// =============================================================================
// Project Name: Memory Management Unit (MMU) Design using Verilog HDL
// Module Name:  mmu_top
// Description:  Top-level wrapper for mapping the MMU design onto the 
//               Xilinx Basys3 FPGA. Drives the 7-segment display and 
//               physical interface (switches, buttons, and LEDs).
// =============================================================================

`timescale 1ns / 1ps

module mmu_top (
    input  wire        clk,       // 100 MHz onboard clock
    input  wire        btnC,      // Center button (Reset, active-high button -> active-low internal reset)
    input  wire        btnU,      // Up button (Enable translation)
    input  wire        btnD,      // Down button (Access Type: 1=Write, 0=Read)
    input  wire        btnL,      // Left button (Config Write Enable)
    input  wire        btnR,      // Right button (Display Multiplexer: 1=Virtual Address, 0=Physical Address)
    input  wire [15:0] sw,        // 16 Slide switches
    
    output wire [15:0] led,       // 16 LEDs
    output reg  [6:0]  seg,       // 7-segment display segments (active-low)
    output reg         dp,        // 7-segment decimal point
    output reg  [3:0]  an         // 7-segment display anodes (active-low)
);

    // -------------------------------------------------------------------------
    // Internal Signals
    // -------------------------------------------------------------------------
    wire        rst_n = ~btnC;    // Invert center button for active-low reset
    wire        enable = btnU;
    wire        access_type = btnD;
    wire        cfg_write = btnL;

    wire [15:0] virtual_address = sw[15:0];
    
    // Config port routing:
    // cfg_vpn (8 bits) <= sw[15:8]
    // cfg_entry (11 bits) <= {Valid(sw[7]), Read_Perm(sw[6]), Write_Perm(sw[5]), PFN(3'd0, sw[4:0])}
    wire [7:0]  cfg_vpn   = sw[15:8];
    wire [10:0] cfg_entry = {sw[7], sw[6], sw[5], 3'b000, sw[4:0]};

    // Outputs from MMU
    wire [15:0] physical_address;
    wire        page_fault;
    wire        protection_fault;
    wire        translation_valid;

    // -------------------------------------------------------------------------
    // Instantiate the MMU Core
    // -------------------------------------------------------------------------
    mmu #(
        .VADDR_WIDTH(16),
        .PADDR_WIDTH(16),
        .OFFSET_WIDTH(8)
    ) mmu_core (
        .clk(clk),
        .rst_n(rst_n),
        .enable(enable),
        .virtual_address(virtual_address),
        .access_type(access_type),
        .cfg_write(cfg_write),
        .cfg_vpn(cfg_vpn),
        .cfg_entry(cfg_entry),
        .physical_address(physical_address),
        .page_fault(page_fault),
        .protection_fault(protection_fault),
        .translation_valid(translation_valid)
    );

    // -------------------------------------------------------------------------
    // LED Status Logic
    // -------------------------------------------------------------------------
    // led[12:0] displays the lower 13 bits of the translated physical address
    // led[13] displays Protection Fault status
    // led[14] displays Page Fault status
    // led[15] displays Translation Valid status
    assign led[12:0] = physical_address[12:0];
    assign led[13]   = protection_fault;
    assign led[14]   = page_fault;
    assign led[15]   = translation_valid;

    // -------------------------------------------------------------------------
    // 7-Segment Display Controller (Multiplexed Hex Display)
    // -------------------------------------------------------------------------
    // Displays either Virtual Address (if btnR is pressed) or Physical Address (default)
    wire [16:0] display_value = btnR ? virtual_address : physical_address;
    
    // Refresh Counter (Refresh frequency approx 380 Hz)
    reg [19:0] refresh_counter;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            refresh_counter <= 20'd0;
        else
            refresh_counter <= refresh_counter + 1'b1;
    end
    
    // Select which display digit to illuminate based on counter upper bits
    wire [1:0] active_digit = refresh_counter[19:18];
    reg  [3:0] hex_digit;
    
    always @(*) begin
        dp = 1'b1; // Default decimal point is OFF (active-low)
        case (active_digit)
            2'b00: begin
                an = 4'b1110; // Enable Digit 0 (Rightmost)
                hex_digit = display_value[3:0];
            end
            2'b01: begin
                an = 4'b1101; // Enable Digit 1
                hex_digit = display_value[7:4];
            end
            2'b10: begin
                an = 4'b1011; // Enable Digit 2
                hex_digit = display_value[11:8];
            end
            2'b11: begin
                an = 4'b0111; // Enable Digit 3 (Leftmost)
                hex_digit = display_value[15:12];
                // Light up DP if showing Virtual Address, turn OFF if Physical Address
                dp = ~btnR; 
            end
            default: begin
                an = 4'b1111;
                hex_digit = 4'h0;
            end
        endcase
    end

    // Hex to 7-Segment Decoder (active-low)
    // Segment ordering: seg[0]=a, seg[1]=b, seg[2]=c, seg[3]=d, seg[4]=e, seg[5]=f, seg[6]=g
    always @(*) begin
        case (hex_digit)
            4'h0: seg = 7'b1000000; // 0
            4'h1: seg = 7'b1111001; // 1
            4'h2: seg = 7'b0100100; // 2
            4'h3: seg = 7'b0110000; // 3
            4'h4: seg = 7'b0011001; // 4
            4'h5: seg = 7'b0010010; // 5
            4'h6: seg = 7'b0000010; // 6
            4'h7: seg = 7'b1111000; // 7
            4'h8: seg = 7'b0000000; // 8
            4'h9: seg = 7'b0010000; // 9
            4'hA: seg = 7'b0001000; // A
            4'hB: seg = 7'b0000011; // b
            4'hC: seg = 7'b1000110; // C
            4'hD: seg = 7'b0100001; // d
            4'hE: seg = 7'b0000110; // E
            4'hF: seg = 7'b0001110; // F
            default: seg = 7'b1111111; // OFF
        endcase
    end

endmodule
