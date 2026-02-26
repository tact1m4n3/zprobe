const std = @import("std");

const flash = @import("flash.zig");
pub const Memory = @import("Memory.zig");
pub const Debug = @import("Debug.zig");
pub const CoreId = Debug.CoreId;
pub const CoreInfo = Debug.CoreInfo;
pub const RegisterId = Debug.RegisterId;

pub const Target = @This();

name: []const u8,
boot_core: CoreId,
cores: []const CoreId,
memory_map: []const MemoryRegion,
flash_algorithms: []const flash.Algorithm,
memory: Memory,
debug: Debug,

pub fn find_memory_region_kind(
    target: *Target,
    addr: u64,
    len: u64,
) ?Target.MemoryRegion.Kind {
    for (target.memory_map) |region| {
        if (region.offset <= addr and addr + len < region.offset + region.length) {
            return region.kind;
        }
    } else return null;
}

pub fn get_boot_core(target: *Target) Core {
    return target.get_core(target.boot_core) orelse @panic("Boot core not found");
}

pub fn get_core(target: *Target, id: CoreId) ?Core {
    return .{
        .id = id,
        .target = target,
    };
}

pub fn run_all(target: *Target) !void {
    try target.debug.run(.all);
}

pub fn halt_all(target: *Target) !void {
    try target.debug.halt(.all);
}

pub fn reset_all(target: *Target) !void {
    try target.debug.reset(.all);
}

pub fn halt_reset_all(target: *Target) !void {
    try target.debug.halt_reset(.all);
}

pub const MemoryRegion = struct {
    offset: u64,
    length: u64,
    kind: Kind,

    pub const Kind = union(enum) {
        flash,
        ram,
    };
};

pub const Core = struct {
    target: *Target,
    id: CoreId,

    pub fn info(core: Core) CoreInfo {
        return core.target.debug.core_info(core.id);
    }

    /// Returns true if the core is halted.
    pub fn is_halted(core: Core) !bool {
        return try core.target.debug.is_halted(core.id);
    }

    /// Halts core.
    pub fn halt(core: Core) !void {
        try core.target.debug.halt(.{ .id = core.id });
    }

    /// Resumes execution on core.
    pub fn run(core: Core) !void {
        try core.target.debug.run(.{ .id = core.id });
    }

    /// Resets core. After this reset the core will be running.
    pub fn reset(core: Core) !void {
        try core.target.debug.reset(.{ .id = core.id });
    }

    /// Resets core. After this reset the core will be halted.
    pub fn halt_reset(core: Core) !void {
        try core.target.debug.halt_reset(.{ .id = core.id });
    }

    /// Reads from a cpu register. The core must be halted.
    pub fn read_register(core: Core, reg: RegisterId) !u64 {
        if (!try core.is_halted()) return error.CoreNotHalted;
        return try core.read_register(reg);
    }

    /// Writes to a cpu register. The core must be halted.
    pub fn write_register(core: Core, reg: RegisterId, value: u64) !void {
        if (!try core.is_halted()) return error.CoreNotHalted;
        try core.write_register(reg, value);
    }
};
