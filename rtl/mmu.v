// =============================================================================
// Project Name: Memory Management Unit (MMU) Design using Verilog HDL
// Module Name:  mmu
// Description:  A parameterized, synthesizable Memory Management Unit (MMU)
//               with dynamic Page Table configuration, memory protection 
//               checks, and fault flag generation.
//
// Concepts Demonstrated:
// - Address Translation (Virtual to Physical)
// - Page Table Lookup (Indexed Registers)
// - Memory Protection (Valid/Invalid pages, Read/Write permissions)
// - Dynamic Page Table Configuration
// - Synchronous VLSI Design Flow
// =============================================================================

`timescale 1ns / 1ps

module mmu #(
    parameter VADDR_WIDTH  = 16, // Virtual Address Width
    parameter PADDR_WIDTH  = 16, // Physical Address Width
    parameter OFFSET_WIDTH = 8   // Offset Width (Page Size = 2^OFFSET_WIDTH = 256 Bytes)
)(
    // System Signals
    input  wire                     clk,               // System Clock
    input  wire                     rst_n,             // Active-low Reset

    // Translation Interface
    input  wire                     enable,            // Translation Enable
    input  wire [VADDR_WIDTH-1:0]   virtual_address,   // Virtual Address Input
    input  wire                     access_type,       // Access Type (0 = Read, 1 = Write)

    // Configuration Interface (Operating System Port)
    input  wire                     cfg_write,         // Configuration Write Enable
    input  wire [VPN_WIDTH-1:0]     cfg_vpn,           // VPN to configure
    input  wire [ENTRY_WIDTH-1:0]   cfg_entry,         // Configuration Entry Input

    // Outputs
    output reg  [PADDR_WIDTH-1:0]   physical_address,  // Translated Physical Address
    output reg                      page_fault,        // Asserted if page is invalid
    output reg                      protection_fault,  // Asserted if permission is violated
    output reg                      translation_valid  // Asserted if translation succeeds
);

    // -------------------------------------------------------------------------
    // Derived Parameters
    // -------------------------------------------------------------------------
    localparam VPN_WIDTH   = VADDR_WIDTH - OFFSET_WIDTH; // Virtual Page Number Width
    localparam PFN_WIDTH   = PADDR_WIDTH - OFFSET_WIDTH; // Physical Frame Number Width
    localparam NUM_PAGES   = (1 << VPN_WIDTH);           // Total Page Table Entries (2^VPN)
    
    // Entry Format: {Valid_Bit, Read_Perm, Write_Perm, PFN}
    localparam ENTRY_WIDTH = 3 + PFN_WIDTH; 

    // -------------------------------------------------------------------------
    // Page Table Register Array (RAM/Registers)
    // -------------------------------------------------------------------------
    reg [ENTRY_WIDTH-1:0] page_table [0:NUM_PAGES-1];

    // -------------------------------------------------------------------------
    // Address Parsing (Combinational)
    // -------------------------------------------------------------------------
    wire [VPN_WIDTH-1:0]   vpn    = virtual_address[VADDR_WIDTH-1:OFFSET_WIDTH];
    wire [OFFSET_WIDTH-1:0] offset = virtual_address[OFFSET_WIDTH-1:0];

    // -------------------------------------------------------------------------
    // Page Table Entry Field Extraction (Combinational)
    // -------------------------------------------------------------------------
    wire [ENTRY_WIDTH-1:0] pt_entry = page_table[vpn];
    wire                   entry_valid      = pt_entry[ENTRY_WIDTH-1];   // Valid bit (MSB)
    wire                   entry_read_perm  = pt_entry[ENTRY_WIDTH-2];   // Read Permission bit
    wire                   entry_write_perm = pt_entry[ENTRY_WIDTH-3];   // Write Permission bit
    wire [PFN_WIDTH-1:0]   entry_pfn        = pt_entry[PFN_WIDTH-1:0];   // PFN (LSBs)

    // -------------------------------------------------------------------------
    // Sequential Control Logic (Page Table Updates and Translation)
    // -------------------------------------------------------------------------
    integer i;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // 1. Reset all Page Table Entries to Invalid
            for (i = 0; i < NUM_PAGES; i = i + 1) begin
                page_table[i] <= {ENTRY_WIDTH{1'b0}};
            end

            // 2. Pre-populate some entries for default demonstration/testing
            // Entry Format: {Valid, Read, Write, PFN[7:0]}
            
            // VPN 8'h00: Valid, R/W permitted, maps to PFN 8'h0A
            page_table[8'h00] <= {1'b1, 1'b1, 1'b1, 8'h0A};
            
            // VPN 8'h01: Valid, Read-Only, maps to PFN 8'h0B
            page_table[8'h01] <= {1'b1, 1'b1, 1'b0, 8'h0B};
            
            // VPN 8'h02: Valid, Write-Only, maps to PFN 8'h0C
            page_table[8'h02] <= {1'b1, 1'b0, 1'b1, 8'h0C};
            
            // VPN 8'h03 is left initialized to all zeros (Invalid -> Page Fault test case)

            // Reset translation outputs
            physical_address  <= {PADDR_WIDTH{1'b0}};
            page_fault        <= 1'b0;
            protection_fault  <= 1'b0;
            translation_valid <= 1'b0;

        end else begin
            // 1. Handle Page Table Updates (dynamic config via CPU/OS)
            if (cfg_write) begin
                page_table[cfg_vpn] <= cfg_entry;
            end

            // 2. Handle Address Translation and Protection Checking
            if (enable) begin
                if (!entry_valid) begin
                    // Case A: Page is not valid in RAM (Page Fault)
                    physical_address  <= {PADDR_WIDTH{1'b0}};
                    page_fault        <= 1'b1;
                    protection_fault  <= 1'b0;
                    translation_valid <= 1'b0;
                end 
                else if ((access_type == 1'b1 && !entry_write_perm) || 
                         (access_type == 1'b0 && !entry_read_perm)) begin
                    // Case B: Access violates page permissions (Protection Fault)
                    physical_address  <= {PADDR_WIDTH{1'b0}};
                    page_fault        <= 1'b0;
                    protection_fault  <= 1'b1;
                    translation_valid <= 1'b0;
                end 
                else begin
                    // Case C: Translation Successful
                    physical_address  <= {entry_pfn, offset};
                    page_fault        <= 1'b0;
                    protection_fault  <= 1'b0;
                    translation_valid <= 1'b1;
                end
            end else begin
                // Translation disabled
                physical_address  <= {PADDR_WIDTH{1'b0}};
                page_fault        <= 1'b0;
                protection_fault  <= 1'b0;
                translation_valid <= 1'b0;
            end
        end
    end

endmodule
