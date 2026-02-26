const std = @import("std");
const zprobe = @import("zprobe");
const Mem_AP = zprobe.arch.ARM_DebugInterface.Mem_AP;

pub fn main() !void {
    var debug_allocator: std.heap.DebugAllocator(.{}) = .init;
    defer _ = debug_allocator.deinit();
    const allocator = debug_allocator.allocator();

    var probe: zprobe.Probe = try .create(allocator, .{});
    defer probe.destroy(allocator);

    try probe.attach(.mhz(10));
    defer probe.detach();

    var rp2350: zprobe.chips.RP2350 = undefined;
    try rp2350.init(probe);
    defer rp2350.deinit();

    // var dmstatus: regs.dmstatus = undefined;
    // try rp2350.riscv_dm_ap.read(0x44, std.mem.asBytes(&dmstatus));
    // std.debug.print("dmstatus: {any}\n", .{dmstatus});

    var dmcontrol = try regs.dmcontrol.read(&rp2350.riscv_dm_ap);
    dmcontrol.dmactive = 1;
    dmcontrol.hasel = 1;
    try regs.dmcontrol.write(&rp2350.riscv_dm_ap, dmcontrol);
    dmcontrol = try regs.dmcontrol.read(&rp2350.riscv_dm_ap);
    dmcontrol.hartsel = std.math.maxInt(u10);
    dmcontrol.hartselhi = std.math.maxInt(u10);
    std.debug.print("hartsel full: {b}\n", .{@as(u20, dmcontrol.hartselhi) << 10 | dmcontrol.hartsel});
    try regs.dmcontrol.write(&rp2350.riscv_dm_ap, dmcontrol);
    dmcontrol = try regs.dmcontrol.read(&rp2350.riscv_dm_ap);
    std.debug.print("hartsel after: {b}\n", .{@as(u20, dmcontrol.hartselhi) << 10 | dmcontrol.hartsel});
}

pub const regs = struct {
    pub const dmstatus = Register(0x44, packed struct(u32) {
        /// 0-3: Version of the debug module
        version: u4,
        /// 4: Configuration String Pointer Valid
        confstrptrvalid: u1,
        /// 5: Has Reset Halt Request
        hasresethalreq: u1,
        /// 6: Authentication Busy
        authbusy: u1,
        /// 7: Authenticated
        authenticated: u1,
        /// 8: Any Halted
        anyhalted: u1,
        /// 9: All Halted
        allhalted: u1,
        /// 10: Any Running
        anyrunning: u1,
        /// 11: All Running
        allrunning: u1,
        /// 12: Any Unavailable
        anyunavail: u1,
        /// 13: All Unavailable
        allunavail: u1,
        /// 14: Any Non-existent
        anynonexistent: u1,
        /// 15: All Non-existent
        allnonexistent: u1,
        /// 16: Any Resume Acknowledged
        anyresumeack: u1,
        /// 17: All Resume Acknowledged
        allresumeack: u1,
        /// 18: Any Have Reset
        anyhavereset: u1,
        /// 19: All Have Reset
        allhavereset: u1,
        /// 20-21: Reserved (must be 0)
        reserved0: u2,
        /// 22: Implicit Ebreak
        impebreak: u1,
        /// 23-31: Reserved (must be 0)
        reserved1: u9,
    });

    pub const dmcontrol = Register(0x40, packed struct(u32) {
        /// 0: DM Active - Resets the DM when 0
        dmactive: u1,
        /// 1: NDM Reset - Resets the whole system (except DM)
        ndmreset: u1,
        /// 2: Clear Reset Halt Request
        clrresethaltreq: u1,
        /// 3: Set Reset Halt Request
        setresethaltreq: u1,
        /// 4-5: Reserved
        reserved0: u2,
        /// 6-15: Hart Select High (bits 10-19 of the hart selector)
        hartselhi: u10,
        /// 16-25: Hart Select Low (bits 0-9 of the hart selector)
        hartsel: u10,
        /// 26: Hart Array Select (0 = single hart, 1 = multiple/array)
        hasel: u1,
        /// 27: Reserved
        reserved1: u1,
        /// 28: Acknowledge Have Reset - Clears havereset sticky bit
        ackhavereset: u1,
        /// 29: Hart Reset - Resets the selected hart(s)
        hartreset: u1,
        /// 30: Resume Request - Resumes the selected hart(s)
        resumereq: u1,
        /// 31: Halt Request - Halts the selected hart(s)
        haltreq: u1,
    });
};

pub fn Register(reg_addr: u32, comptime T: type) type {
    return struct {
        pub const Type = T;
        pub const addr = reg_addr;

        pub inline fn raw_read(memory: *Mem_AP) !u32 {
            var buf: [1]u32 = undefined;
            try memory.read_u32(reg_addr, &buf);
            return buf[0];
        }

        pub inline fn raw_write(memory: *Mem_AP, value: u32) !void {
            try memory.write_u32(reg_addr, &.{value});
        }

        pub inline fn read(memory: *Mem_AP) !T {
            return @bitCast(try raw_read(memory));
        }

        pub inline fn write(memory: *Mem_AP, value: T) !void {
            try raw_write(memory, @bitCast(value));
        }

        pub inline fn modify(memory: *Mem_AP, value: anytype) !void {
            var new = try read(memory);
            inline for (@typeInfo(@TypeOf(value)).@"struct".fields) |field| {
                @field(new, field.name) = @field(value, field.name);
            }
            try write(memory, new);
        }
    };
}
