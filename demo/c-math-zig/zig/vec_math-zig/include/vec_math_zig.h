#ifndef ZIG_ANYTHING_vec_math_zig_H
#define ZIG_ANYTHING_vec_math_zig_H
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif

size_t zig_anything_call(size_t fn_ptr, size_t fn_len, size_t args_ptr, size_t args_len, size_t out_len_ptr);
void zig_anything_free(size_t ptr, size_t len);
double clamp_double(double x, double lo, double hi);
double lerp_double(double a, double b, double t);
#ifdef __cplusplus
}
#endif
#endif
