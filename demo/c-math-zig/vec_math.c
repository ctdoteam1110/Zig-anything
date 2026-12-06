double clamp_double(double x, double lo, double hi) {
    if (x < lo) return lo;
    if (x > hi) return hi;
    return x;
}

double lerp_double(double a, double b, double t) {
    return a + (b - a) * t;
}
