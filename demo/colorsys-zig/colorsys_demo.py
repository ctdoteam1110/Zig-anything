def clamp01(x: float) -> float:
    if x < 0.0:
        return 0.0
    if x > 1.0:
        return 1.0
    return x


def rgb_to_yiq_y(r: float, g: float, b: float) -> float:
    if r < 0.0 or g < 0.0 or b < 0.0:
        raise ValueError("negative channel")
    return 0.30 * r + 0.59 * g + 0.11 * b
