pub const RISC_V_DebugModule = @This();

pub const Vtable = struct {
    read_reg: *const fn () void,
};
