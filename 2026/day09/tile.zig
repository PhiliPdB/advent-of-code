pub const Tile = enum {
    Vertical,
    Horizontal,
    DownRight,
    DownLeft,
    UpRight,
    UpLeft,
    Obstructed,
    Any,

    pub fn fromChar(c: u8) @This() {
        return switch (c) {
            '|' => @This().Vertical,
            '-' => @This().Horizontal,
            'F' => @This().DownRight,
            '7' => @This().DownLeft,
            'L' => @This().UpRight,
            'J' => @This().UpLeft,
            '#' => @This().Obstructed,
            '.' => @This().Any,
            else => @panic("Invalid tile character"),
        };
    }

    pub fn toChar(self: @This()) u8 {
        return switch (self) {
            .Vertical => '|',
            .Horizontal => '-',
            .DownRight => 'F',
            .DownLeft => '7',
            .UpRight => 'L',
            .UpLeft => 'J',
            .Obstructed => '#',
            .Any => '.',
        };
    }

    pub fn baseCost(self: @This()) u64 {
        return switch (self) {
            .Vertical => 2,
            .Horizontal => 3,
            .DownRight => 5,
            .DownLeft => 7,
            .UpRight => 11,
            .UpLeft => 13,
            .Obstructed => 0,
            .Any => 0,
        };
    }
};
