// =============================================================================
// Project Name: Memory Management Unit (MMU) Design using Verilog HDL
// Module Name:  tb_mmu
// Description:  Self-checking testbench to verify translation, page faults,
//               permission violations, and configuration interface of the MMU.
// =============================================================================

`timescale 1ns / 1ps

module tb_mmu;

    // -------------------------------------------------------------------------
    // Testbench Parameters
    // -------------------------------------------------------------------------
    parameter VADDR_WIDTH  = 16;
    parameter PADDR_WIDTH  = 16;
    parameter OFFSET_WIDTH = 8;
    
    localparam VPN_WIDTH   = VADDR_WIDTH - OFFSET_WIDTH;
    localparam PFN_WIDTH   = PADDR_WIDTH - OFFSET_WIDTH;
    localparam ENTRY_WIDTH = 3 + PFN_WIDTH;

    // -------------------------------------------------------------------------
    // Device Under Test (DUT) Inputs (Registers)
    // -------------------------------------------------------------------------
    reg                     clk;
    reg                     rst_n;
    reg                     enable;
    reg [VADDR_WIDTH-1:0]   virtual_address;
    reg                     access_type;
    reg                     cfg_write;
    reg [VPN_WIDTH-1:0]     cfg_vpn;
    reg [ENTRY_WIDTH-1:0]   cfg_entry;

    // -------------------------------------------------------------------------
    // Device Under Test (DUT) Outputs (Wires)
    // -------------------------------------------------------------------------
    wire [PADDR_WIDTH-1:0]  physical_address;
    wire                    page_fault;
    wire                    protection_fault;
    wire                    translation_valid;

    // -------------------------------------------------------------------------
    // DUT Instantiation
    // -------------------------------------------------------------------------
    mmu #(
        .VADDR_WIDTH(VADDR_WIDTH),
        .PADDR_WIDTH(PADDR_WIDTH),
        .OFFSET_WIDTH(OFFSET_WIDTH)
    ) uut (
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
    // Clock Generator (100 MHz clock, 10ns period)
    // -------------------------------------------------------------------------
    always begin
        #5 clk = ~clk;
    end

    // -------------------------------------------------------------------------
    // Helper Tasks for Readable Testbench Code
    // -------------------------------------------------------------------------
    task reset_system;
        begin
            rst_n = 1'b0;
            enable = 1'b0;
            virtual_address = 0;
            access_type = 0;
            cfg_write = 0;
            cfg_vpn = 0;
            cfg_entry = 0;
            #20; // Hold reset for 2 cycles
            rst_n = 1'b1;
            #10;
        end
    endtask

    task configure_page(
        input [VPN_WIDTH-1:0] vpn,
        input valid,
        input read_perm,
        input write_perm,
        input [PFN_WIDTH-1:0] pfn
    );
        begin
            @(posedge clk);
            cfg_write = 1'b1;
            cfg_vpn = vpn;
            cfg_entry = {valid, read_perm, write_perm, pfn};
            @(posedge clk);
            cfg_write = 1'b0;
        end
    endtask

    task verify_translation(
        input [VADDR_WIDTH-1:0] vaddr,
        input acc_type, // 0 = Read, 1 = Write
        input [PADDR_WIDTH-1:0] expected_paddr,
        input expected_valid,
        input expected_page_fault,
        input expected_prot_fault,
        input [127:0] test_name
    );
        begin
            @(posedge clk);
            enable = 1'b1;
            virtual_address = vaddr;
            access_type = acc_type;
            
            // Wait for sequential outputs of the MMU (1 cycle)
            @(posedge clk);
            #1; // Minor offset to read outputs after clock transition
            
            if (physical_address   === expected_paddr &&
                translation_valid  === expected_valid &&
                page_fault         === expected_page_fault &&
                protection_fault   === expected_prot_fault) begin
                $display("[PASS] %s: Vaddr=0x%04X, Access=%s -> Paddr=0x%04X, Valid=%b, PF=%b, PRF=%b",
                         test_name, vaddr, (acc_type ? "WR" : "RD"), physical_address, 
                         translation_valid, page_fault, protection_fault);
            end else begin
                $display("[FAIL] %s: Vaddr=0x%04X, Access=%s", test_name, vaddr, (acc_type ? "WR" : "RD"));
                $display("       Expected: Paddr=0x%04X, Valid=%b, PF=%b, PRF=%b", 
                         expected_paddr, expected_valid, expected_page_fault, expected_prot_fault);
                $display("       Actual  : Paddr=0x%04X, Valid=%b, PF=%b, PRF=%b", 
                         physical_address, translation_valid, page_fault, protection_fault);
            end
            enable = 1'b0;
        end
    endtask

    // -------------------------------------------------------------------------
    // Main Test Stimulus
    // -------------------------------------------------------------------------
    initial begin
        // Setup waveform dumping for simulation output
        $dumpfile("mmu_simulation.vcd");
        $dumpvars(0, tb_mmu);

        clk = 0;
        $display("================================================================");
        $display("Starting MMU Verification Testbench");
        $display("================================================================");
        
        // ---------------------------------------------------------------------
        // Test Case 0: Reset verification
        // ---------------------------------------------------------------------
        $display("\n--- Test Case 0: Reset and Initial State ---");
        reset_system();
        #1;
        if (physical_address === 16'h0000 && page_fault === 0 && protection_fault === 0 && translation_valid === 0) begin
            $display("[PASS] Reset values are correct.");
        } else begin
            $display("[FAIL] Reset values mismatch.");
        end

        // ---------------------------------------------------------------------
        // Test Case 1: Valid Translation - Read from R/W Page (VPN=8'h00)
        // ---------------------------------------------------------------------
        $display("\n--- Test Case 1: Valid Translation - Read from R/W Page ---");
        // VPN=00, Offset=45 -> Expected PFN=0A -> Expected Physical Address = 16'h0A45
        verify_translation(16'h0045, 1'b0, 16'h0A45, 1'b1, 1'b0, 1'b0, "TC1: Read VPN 0x00");

        // ---------------------------------------------------------------------
        // Test Case 2: Valid Translation - Write to R/W Page (VPN=8'h00)
        // ---------------------------------------------------------------------
        $display("\n--- Test Case 2: Valid Translation - Write to R/W Page ---");
        // VPN=00, Offset=AA -> Expected PFN=0A -> Expected Physical Address = 16'h0AAA
        verify_translation(16'h00AA, 1'b1, 16'h0AAA, 1'b1, 1'b0, 1'b0, "TC2: Write VPN 0x00");

        // ---------------------------------------------------------------------
        // Test Case 3: Page Fault Test (VPN=8'h03 - Unmapped/Invalid page)
        // ---------------------------------------------------------------------
        $display("\n--- Test Case 3: Page Fault on Invalid Page ---");
        // VPN=03, Offset=12 -> Expected Paddr=0000, Valid=0, PF=1, PRF=0
        verify_translation(16'h0312, 1'b0, 16'h0000, 1'b0, 1'b1, 1'b0, "TC3: Read invalid VPN 0x03");

        // ---------------------------------------------------------------------
        // Test Case 4: Protection Fault Test - Write to Read-Only Page (VPN=8'h01)
        // ---------------------------------------------------------------------
        $display("\n--- Test Case 4: Protection Fault - Write to Read-Only ---");
        // VPN=01, Offset=50 -> Expected Paddr=0000, Valid=0, PF=0, PRF=1
        verify_translation(16'h0150, 1'b1, 16'h0000, 1'b0, 1'b0, 1'b1, "TC4: Write to R-Only VPN 0x01");

        // ---------------------------------------------------------------------
        // Test Case 5: Protection Fault Test - Read from Write-Only Page (VPN=8'h02)
        // ---------------------------------------------------------------------
        $display("\n--- Test Case 5: Protection Fault - Read from Write-Only ---");
        // VPN=02, Offset=99 -> Expected Paddr=0000, Valid=0, PF=0, PRF=1
        verify_translation(16'h0299, 1'b0, 16'h0000, 1'b0, 1'b0, 1'b1, "TC5: Read from W-Only VPN 0x02");

        // ---------------------------------------------------------------------
        // Test Case 6: Dynamic Configuration via OS Interface
        // ---------------------------------------------------------------------
        $display("\n--- Test Case 6: Dynamic Page Table Configuration ---");
        // Map VPN 0x03 -> Valid, Read/Write, PFN 0xF0
        $display("Configuring VPN 0x03 to map to PFN 0xF0 (Read/Write permitted)...");
        configure_page(8'h03, 1'b1, 1'b1, 1'b1, 8'hF0);
        
        // Retest translation on VPN 0x03 (Offset=25) -> Expected Paddr = 16'hF025
        verify_translation(16'h0325, 1'b0, 16'hF025, 1'b1, 1'b0, 1'b0, "TC6a: Read VPN 0x03 (Post-cfg)");
        verify_translation(16'h0325, 1'b1, 16'hF025, 1'b1, 1'b0, 1'b0, "TC6b: Write VPN 0x03 (Post-cfg)");

        // ---------------------------------------------------------------------
        // Test Case 7: Disabled MMU Translation Checks
        // ---------------------------------------------------------------------
        $display("\n--- Test Case 7: MMU Disabled Verification ---");
        @(posedge clk);
        enable = 1'b0; // Disable translation explicitly
        virtual_address = 16'h0045; // Valid R/W page VPN=00
        access_type = 1'b0;
        @(posedge clk);
        #1;
        if (physical_address === 16'h0000 && page_fault === 0 && protection_fault === 0 && translation_valid === 0) begin
            $display("[PASS] Translation disabled returns zero outputs and no faults.");
        } else begin
            $display("[FAIL] Translation disabled error.");
        end

        // ---------------------------------------------------------------------
        // Test Case 8: Boundary Address Test
        // ---------------------------------------------------------------------
        $display("\n--- Test Case 8: Boundary Address (Offset limits) ---");
        // Check Offset 8'h00 (Lower Boundary)
        verify_translation(16'h0000, 1'b0, 16'h0A00, 1'b1, 1'b0, 1'b0, "TC8a: Low boundary (Offset 0x00)");
        // Check Offset 8'hFF (Upper Boundary)
        verify_translation(16'h00FF, 1'b0, 16'h0AFF, 1'b1, 1'b0, 1'b0, "TC8b: High boundary (Offset 0xFF)");

        $display("\n================================================================");
        $display("MMU Verification Testbench Completed Successfully");
        $display("================================================================");
        $finish;
    end

endmodule
