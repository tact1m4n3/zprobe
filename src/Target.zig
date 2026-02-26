const std = @import("std");

const flash = @import("flash.zig");
pub const Memory = @import("Memory.zig");
pub const Debug = @import("Debug.zig");
pub const CoreId = Debug.CoreId;
pub const CoreSelect = Debug.CoreSelect;
pub const RegisterId = Debug.RegisterId;

pub const Target = @This();

name: []const u8,
boot_core: CoreId,
cores: []const CoreInfo,
memory_map: []const MemoryRegion,
flash_algorithms: []const flash.Algorithm,
memory: Memory,
debug: Debug,

pub const CoreInfo = struct {
    id: CoreId,
    arch: Arch,
    endian: std.builtin.Endian,

    // TODO: maybe make a tagged union with a custom variant or use a struct with
    // decl literals (I would like to explore the latter one)
    pub const Arch = enum {
        thumb,
        riscv32,
    };
};

pub const MemoryRegion = struct {
    offset: u64,
    length: u64,
    kind: Kind,

    pub const Kind = union(enum) {
        flash,
        ram,
    };
};

/// Returns true if the core is halted.
pub fn is_halted(target: *Target, core_id: CoreId) !bool {
    const state = try target.debug.is_halted(core_id);
    return state;
}

/// Halts all selected cores.
pub fn halt(target: *Target, core_select: CoreSelect) !void {
    const core_mask = target.resolve_core_select(core_select);
    try target.ensure_core_mask_attached(core_mask);
    try target.debug.halt(core_mask.subtract(target.halted_cores));
    target.halted_cores = target.halted_cores.combine(core_mask);
}

/// Resumes execution on all selected cores.
pub fn run(target: *Target, raw_core_mask: CoreMask) !void {
    const core_mask = raw_core_mask.apply_mask(target.valid_cores);
    try target.ensure_core_mask_attached(core_mask);
    try target.debug.run(core_mask);
    target.halted_cores = target.halted_cores.subtract(core_mask);
}

/// Resets all selected cores. After this reset the selected cores will be running.
pub fn reset(target: *Target, raw_core_mask: CoreMask) !void {
    const core_mask = raw_core_mask.apply_mask(target.valid_cores);
    try target.ensure_core_mask_attached(core_mask);
    try target.debug.reset(core_mask);
    target.halted_cores = target.halted_cores.subtract(core_mask);
}

/// Resets all selected cores. After this reset the selected cores will be halted.
pub fn halt_reset(target: *Target, raw_core_mask: CoreMask) !void {
    const core_mask = raw_core_mask.apply_mask(target.valid_cores);
    try target.ensure_core_mask_attached(core_mask);
    try target.debug.halt_reset(core_mask);
    target.halted_cores = target.halted_cores.combine(core_mask);
}

/// Reads from a cpu register. The core must be halted.
pub fn read_register(target: *Target, core_id: CoreId, reg: RegisterId) !u64 {
    if (!target.halted_cores.is_selected(core_id)) return error.RegisterReadWhileCoreRunning;
    try target.ensure_core_attached(core_id);
    return target.debug.read_register(core_id, reg);
}

/// Writes to a cpu register. The core must be halted.
pub fn write_register(target: *Target, core_id: CoreId, reg: RegisterId, value: u64) !void {
    if (!target.halted_cores.is_selected(core_id)) return error.RegisterWriteWhileCoreRunning;
    try target.ensure_core_attached(core_id);
    return target.debug.write_register(core_id, reg, value);
}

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

fn resolve_core_select(target: *Target, core_select: CoreSelect) CoreMask {
    if (target.valid_cores == .empty) {
        for (target.cores) |core| {
            target.valid_cores = target.valid_cores.combine(.with_id(core.id));
        }
    }

    return switch (core_select) {
        .all => target.valid_cores,
        .boot => target.cores[0].id,
        .id => |id| .with_id(id),
    };
}

fn ensure_core_attached(target: *Target, core_id: CoreId) !void {
    if (target.attached_cores.is_selected(core_id)) return;
    try target.debug.attach(core_id, target.halted_cores.is_selected(core_id));
    target.attached_cores = target.attached_cores.combine(.with_id(core_id));
}

fn ensure_core_mask_attached(target: *Target, core_mask: CoreMask) !void {
    if (target.attached_cores.contains_all(core_mask)) return;

    for (0..std.math.maxInt(u6)) |i| {
        const id: CoreId = .num(@intCast(i));
        if (core_mask.is_selected(id)) {
            try target.debug.attach(id, target.halted_cores.is_selected(id));
        }
    }
    target.attached_cores = target.attached_cores.combine(core_mask);
}
