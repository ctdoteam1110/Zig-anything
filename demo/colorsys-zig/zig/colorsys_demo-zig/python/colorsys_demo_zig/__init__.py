"""Generated zig-anything Python ctypes bridge for colorsys_demo.py."""
import ctypes
import json
import math
import os
import sys

_PKG_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
_CANDIDATES = [
    os.path.join(_PKG_ROOT, "zig-out", "bin", "colorsys_demo_zig.dll"),
    os.path.join(_PKG_ROOT, "zig-out", "lib", "libcolorsys_demo_zig.so"),
    os.path.join(_PKG_ROOT, "zig-out", "lib", "libcolorsys_demo_zig.dylib"),
    os.path.join(_PKG_ROOT, "zig-out", "lib", "colorsys_demo_zig.dll"),
]
_LIB = None

def _load_lib():
    global _LIB
    if _LIB is not None:
        return _LIB
    for p in _CANDIDATES:
        if os.path.exists(p):
            lib = ctypes.CDLL(p)
            lib.zig_anything_call.argtypes = [ctypes.c_size_t, ctypes.c_size_t, ctypes.c_size_t, ctypes.c_size_t, ctypes.c_size_t]
            lib.zig_anything_call.restype = ctypes.c_size_t
            lib.zig_anything_free.argtypes = [ctypes.c_size_t, ctypes.c_size_t]
            lib.zig_anything_free.restype = None
            _LIB = lib
            return lib
    raise RuntimeError("zig-anything: missing shared library under zig-out (run `zig-anything build`)")

def _encode(v):
    if isinstance(v, float):
        if math.isnan(v):
            return {"$num": "NaN"}
        if math.isinf(v):
            return {"$num": "Infinity" if v > 0 else "-Infinity"}
        if v == 0.0 and math.copysign(1.0, v) < 0:
            return {"$num": "-0"}
        return v
    if isinstance(v, (list, tuple)):
        return [_encode(x) for x in v]
    if isinstance(v, dict):
        return {str(k): _encode(val) for k, val in v.items()}
    return v

def _decode(v):
    if isinstance(v, dict):
        if len(v) == 1 and "$num" in v:
            s = v["$num"]
            if s == "NaN": return float("nan")
            if s == "Infinity": return float("inf")
            if s == "-Infinity": return float("-inf")
            if s == "-0": return -0.0
        return {k: _decode(val) for k, val in v.items()}
    if isinstance(v, list):
        return [_decode(x) for x in v]
    return v

_ERRORS = {
    "ValueError": ValueError,
    "TypeError": TypeError,
    "ZeroDivisionError": ZeroDivisionError,
    "KeyError": KeyError,
    "IndexError": IndexError,
    "RangeError": OverflowError,
    "RuntimeError": RuntimeError,
}

def _call_zig(fn_name, *args):
    lib = _load_lib()
    fn_b = fn_name.encode("utf-8")
    args_b = json.dumps([_encode(a) for a in args]).encode("utf-8")
    fn_buf = ctypes.create_string_buffer(fn_b)
    args_buf = ctypes.create_string_buffer(args_b)
    out_len = ctypes.c_size_t(0)
    out_ptr = lib.zig_anything_call(
        ctypes.addressof(fn_buf), len(fn_b),
        ctypes.addressof(args_buf), len(args_b),
        ctypes.addressof(out_len),
    )
    raw = ctypes.string_at(out_ptr, out_len.value)
    lib.zig_anything_free(out_ptr, out_len.value)
    payload = json.loads(raw.decode("utf-8"))
    if "stdout" in payload and payload["stdout"]:
        sys.stdout.write(payload["stdout"])
    if "err" in payload:
        e = payload["err"]
        cls = _ERRORS.get(e.get("type", "RuntimeError"), RuntimeError)
        raise cls(e.get("message", ""))
    return _decode(payload.get("ok"))
def clamp01(*args):
    return _call_zig("clamp01", *args)

def rgb_to_yiq_y(*args):
    return _call_zig("rgb_to_yiq_y", *args)

