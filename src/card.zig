const std = @import("std");

pub fn renderSvg(
    gpa: std.mem.Allocator,
    pkg_name: []const u8,
    unit_id: []const u8,
    lang_label: []const u8,
    matched: usize,
    total: usize,
    speedup: f64,
    gate_passed: bool,
    comparison: []const u8,
) ![]u8 {
    const status_color = if (gate_passed) "#22c55e" else "#ef4444";
    const status_text = if (gate_passed) "GATE PASS" else "GATE FAIL";
    return std.fmt.allocPrint(gpa,
        \\<svg xmlns="http://www.w3.org/2000/svg" width="680" height="220" viewBox="0 0 680 220" role="img" aria-label="zig-anything report card for {s}">
        \\  <defs>
        \\    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
        \\      <stop offset="0%" stop-color="#0d1117"/>
        \\      <stop offset="100%" stop-color="#161b22"/>
        \\    </linearGradient>
        \\  </defs>
        \\  <rect width="680" height="220" rx="14" fill="url(#bg)" stroke="#30363d" stroke-width="1.5"/>
        \\  <path d="M 30 34 L 54 34 L 38 56 L 56 56" stroke="#f7a41d" stroke-width="4" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
        \\  <text x="70" y="51" font-family="ui-monospace, SFMono-Regular, Menlo, monospace" font-size="18" font-weight="700" fill="#f0f6fc">zig-anything · {s}</text>
        \\  <rect x="545" y="28" width="108" height="28" rx="6" fill="{s}" fill-opacity="0.18" stroke="{s}"/>
        \\  <text x="599" y="47" text-anchor="middle" font-family="ui-monospace, monospace" font-size="12" font-weight="700" fill="{s}">{s}</text>
        \\  <text x="30" y="88" font-family="ui-sans-serif, system-ui, sans-serif" font-size="13" fill="#8b949e">Unit: {s} ({s}) · comparison: {s}</text>
        \\  <rect x="30" y="110" width="195" height="80" rx="8" fill="#1f242c"/>
        \\  <text x="46" y="136" font-family="ui-sans-serif, system-ui, sans-serif" font-size="12" fill="#8b949e">Recorded Cases</text>
        \\  <text x="46" y="170" font-family="ui-monospace, monospace" font-size="24" font-weight="700" fill="#f0f6fc">{d}/{d}</text>
        \\  <rect x="242" y="110" width="195" height="80" rx="8" fill="#1f242c"/>
        \\  <text x="258" y="136" font-family="ui-sans-serif, system-ui, sans-serif" font-size="12" fill="#8b949e">Bench Speedup</text>
        \\  <text x="258" y="170" font-family="ui-monospace, monospace" font-size="24" font-weight="700" fill="#f7a41d">{d:.2}x</text>
        \\  <rect x="454" y="110" width="198" height="80" rx="8" fill="#1f242c"/>
        \\  <text x="470" y="136" font-family="ui-sans-serif, system-ui, sans-serif" font-size="12" fill="#8b949e">Target Bridge</text>
        \\  <text x="470" y="170" font-family="ui-monospace, monospace" font-size="20" font-weight="700" fill="#79c0ff">Zig 0.16</text>
        \\</svg>
        \\
    , .{
        pkg_name,
        pkg_name,
        status_color,
        status_color,
        status_color,
        status_text,
        unit_id,
        lang_label,
        comparison,
        matched,
        total,
        speedup,
    });
}

test "renderSvg outputs valid SVG markup" {
    const svg = try renderSvg(std.testing.allocator, "fuzzy-zig", "src/fuzzy.ts", "ts", 100, 100, 14.5, true, "exact");
    defer std.testing.allocator.free(svg);
    try std.testing.expect(std.mem.indexOf(u8, svg, "<svg") != null);
    try std.testing.expect(std.mem.indexOf(u8, svg, "100/100") != null);
}
