const std = @import("std");

const Probe = @import("../Probe.zig");
const ADI = @import("../arch/ARM_DebugInterface.zig");
const Target = @import("../Target.zig");
const flash = @import("../flash.zig");

const RP2350 = @This();

const CORE0_ID: Target.CoreId = .boot;
const CORE1_ID: Target.CoreId = .num(1);

const AP_CORE0: ADI.AP_Address = .{ .address = .{ .v2 = 0x02000 } };
const AP_CORE1: ADI.AP_Address = .{ .address = .{ .v2 = 0x04000 } };
const AP_DM_RISCV: ADI.AP_Address = .{ .address = .{ .v2 = 0x0a000 } };
const RP_AP: ADI.AP_Address = .{ .address = .{ .v2 = 0x80000 } };

adi: *ADI,
core0_ap: ADI.Mem_AP,
core1_ap: ADI.Mem_AP,
cores: ADI.Cortex_M.System(&.{
    CORE0_ID,
    CORE1_ID,
}),
target: Target,

pub fn init(rp2350: *RP2350, probe: Probe) !void {
    const adi = probe.arm_debug_interface() orelse return error.ADI_NotSupported;

    rp2350.adi = adi;
    rp2350.core0_ap = try .init(adi, AP_CORE0);
    rp2350.core1_ap = try .init(adi, AP_CORE1);

    rp2350.cores = .init(.{
        rp2350.core0_ap.memory(),
        rp2350.core1_ap.memory(),
    });

    rp2350.target = .{
        .name = "RP2350",
        .memory_map = comptime &.{
            .{ .offset = 0x10000000, .length = 2048 * 1024, .kind = .flash },
            .{ .offset = 0x20000000, .length = 256 * 1024, .kind = .ram },
        },
        .flash_algorithms = comptime &.{
            .{
                .name = "RP2350-probe-rs",
                .memory_range = .{
                    .start = 0x10000000,
                    .size = 0x8000000,
                },
                .instructions = "8LUDr4ewFEZaTX1EKHgAKAfQXkh4RABogEddSHhEAGiARwEmLnBgHgMoANON4EhIAPAO+QxGAChf0UZIgBwA8Af5ACgB0AxGV+AGlBAiEHhBTE0oUdERIxh4dShN0RIgApAAeAIoCtABKEbRA5MEkgWRFCAAiBghCog4SQjgA5MEkgWRAPDU+BYgAogzSAQhkEczTAAoIkYA0AJGACgFmQSYA5sp0AB4LkxNKCXRGHh1KCLRApgAeAIoBZEBkgfQASga0RQgAIgYIQqIJkkF4ADwrvgWIAKII0gEIZBHI0wAKCJGANACRgAoBtAEkiBIAPCu+AxGACgC0CBGB7DwvRRIAPCl+AAondEDkQaYACgZ0AaYgEcFmIBHF0h4RAGZAWAWSHhEBpkBYBVIeEQEmQFgFEh4RARgE0h4RAOZAWAucAAk2ecFnNfnAPCr+MBGSUYAAENYAABSRQAQUkUAAFJFACBSUAAQUlAAAFJQACBGQwAAngIAAJQBAACIAQAAiAEAAIQBAACCAQAApAIAAKACAADQtQKvCEx8RCB4ASgK0QdIeEQAaIBHBkh4RABogEcAICBw0L0BINC9DgEAABQBAAAQAQAA0LUCrwlJeUQJeAEpDNEPIQkHQBgGSXlEDGgBIhEDEgTYI6BHACDQvQEg0L3aAAAA0gAAANC1Aq8LRglJeUQJeAEpCtEPIQkHQBgGSXlEDGgRRhpGoEcAINC9ASDQvcBGpAAAAKAAAAAGSF/0QEEBYDDuEPcE1EDsgAdA7IEHQL9wRwAAiO0A4NC1Aq+EshAgAHhNKA/RESAAeHUoC9ESIAB4AigL0AEoBdEUIACIGCEKiCFGCeABIAEHYRjQvf/30/8WIAKIBCEgRpBHAUZAQkhBACny0QEhSQfu54C1AK8A3v7eANTU1AAAAAAAAAAAAAAAAAAAAAAAAAAA",
                .init_fn = 1,
                .uninit_fn = 405,
                .program_page_fn = 509,
                .erase_sector_fn = 457,
                .data_section_offset = 0,
                .page_size = 0x1000,
                .erased_byte_value = 0xff,
                .program_page_timeout = 1000,
                .erase_sector_timeout = 3000,
                .sectors = &.{.{ .addr = 0x0, .size = 0x1000 }},
            },
        },
        .memory = rp2350.core0_ap.memory(),
        .debug = rp2350.cores.debug(),
    };
}

pub fn deinit(rp2350: *RP2350) void {
    rp2350.cores.deinit();
}
