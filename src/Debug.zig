const std = @import("std");

const Debug = @This();

ptr: *anyopaque,
vtable: *const Vtable,

pub const InvalidCoreError = error{InvalidCore};

pub const CommandError = error{CommandFailed};
pub const TargetedCommandError = InvalidCoreError || CommandError;

pub const RegisterReadError = InvalidCoreError || error{
    InvalidRegister,
    ReadFailed,
};
pub const RegisterWriteError = InvalidCoreError || error{
    InvalidRegister,
    RegisterOnly32Bit,
    WriteFailed,
};

pub const CoreInfo = struct {
    endian: std.builtin.Endian = .little,
    arch: Arch,

    // TODO: maybe make a tagged union with a custom variant or use a struct with
    // decl literals (I would like to explore the latter one)
    pub const Arch = enum {
        thumb,
        riscv32,
    };
};

pub const Vtable = struct {
    core_info: *const fn (ptr: *anyopaque, core_id: CoreId) ?CoreInfo,

    is_halted: *const fn (ptr: *anyopaque, core_id: CoreId) TargetedCommandError!bool,
    halt: *const fn (ptr: *anyopaque, core_select: CoreSelect) CommandError!void,
    run: *const fn (ptr: *anyopaque, core_select: CoreSelect) CommandError!void,

    reset: *const fn (ptr: *anyopaque, core_select: CoreSelect) CommandError!void,
    halt_reset: *const fn (ptr: *anyopaque, core_select: CoreSelect) CommandError!void,

    read_register: *const fn (ptr: *anyopaque, core_id: CoreId, reg: RegisterId) RegisterReadError!u64,
    write_register: *const fn (ptr: *anyopaque, core_id: CoreId, reg: RegisterId, value: u64) RegisterWriteError!void,
};

pub fn core_info(debug: Debug, core_id: CoreId) ?CoreInfo {
    return debug.vtable.core_info(debug.ptr, core_id);
}

pub fn is_halted(debug: Debug, core_id: CoreId) TargetedCommandError!bool {
    return debug.vtable.is_halted(debug.ptr, core_id);
}

pub fn halt(debug: Debug, core_select: CoreSelect) CommandError!void {
    return debug.vtable.halt(debug.ptr, core_select);
}

pub fn run(debug: Debug, core_select: CoreSelect) CommandError!void {
    return debug.vtable.run(debug.ptr, core_select);
}

pub fn reset(debug: Debug, core_select: CoreSelect) CommandError!void {
    return debug.vtable.reset(debug.ptr, core_select);
}

pub fn halt_reset(debug: Debug, core_select: CoreSelect) CommandError!void {
    return debug.vtable.halt_reset(debug.ptr, core_select);
}

pub fn read_register(debug: Debug, core_id: CoreId, reg: RegisterId) RegisterReadError!u64 {
    return debug.vtable.read_register(debug.ptr, core_id, reg);
}

pub fn write_register(debug: Debug, core_id: CoreId, reg: RegisterId, value: u64) RegisterWriteError!void {
    return debug.vtable.write_register(debug.ptr, core_id, reg, value);
}

pub const CoreId = u16;

pub const CoreSelect = union(enum) {
    all,
    id: CoreId,

    pub fn is(core_select: CoreSelect, id: CoreId) bool {
        return switch (core_select) {
            .all => true,
            .id => |selected_id| selected_id == id,
        };
    }
};

pub const RegisterId = union(enum) {
    instruction_pointer,
    stack_pointer,
    frame_pointer,
    return_address,

    return_value,
    arg: u16,

    number: u16,
};
