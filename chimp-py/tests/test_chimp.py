"""Tests for 64-bit Chimp encoder/decoder."""

import math

from chimp_encoding.chimp import ChimpDecoder, ChimpEncoder


def _roundtrip(values: list[float]) -> list[float]:
    encoder = ChimpEncoder()
    for v in values:
        encoder.add_value(v)
    encoder.close()
    decoder = ChimpDecoder(encoder.get_bytes())
    return decoder.get_values()


class TestChimpRoundtrip:
    def test_single_value(self) -> None:
        assert _roundtrip([42.0]) == [42.0]

    def test_identical_values(self) -> None:
        values = [3.14] * 10
        assert _roundtrip(values) == values

    def test_similar_values(self) -> None:
        values = [23.5, 23.6, 23.4, 24.0, 22.9, 23.1]
        assert _roundtrip(values) == values

    def test_zero(self) -> None:
        assert _roundtrip([0.0]) == [0.0]

    def test_negative_values(self) -> None:
        values = [-1.0, -2.5, -100.123, -0.001]
        assert _roundtrip(values) == values

    def test_mixed_sign_values(self) -> None:
        values = [1.0, -1.0, 2.0, -2.0, 0.0, -0.0]
        result = _roundtrip(values)
        for orig, decoded in zip(values, result, strict=True):
            assert orig == decoded or (math.copysign(1, orig) == math.copysign(1, decoded))

    def test_large_values(self) -> None:
        values = [1e100, 1e200, 1e-100, 1e-200]
        assert _roundtrip(values) == values

    def test_infinity(self) -> None:
        values = [float("inf"), float("-inf")]
        assert _roundtrip(values) == values

    def test_subnormals(self) -> None:
        values = [5e-324, 1e-323, 2.2e-308]
        assert _roundtrip(values) == values

    def test_temperature_like_data(self) -> None:
        """Simulate slowly-changing temperature readings."""
        values = [
            20.1,
            20.2,
            20.15,
            20.3,
            20.25,
            20.4,
            20.35,
            20.5,
            20.45,
            20.6,
            20.55,
            20.7,
            20.65,
            20.8,
            20.75,
            20.9,
        ]
        assert _roundtrip(values) == values

    def test_longer_sequence(self) -> None:
        values = [float(i) * 0.1 for i in range(200)]
        assert _roundtrip(values) == values

    def test_integers_as_doubles(self) -> None:
        values = [float(i) for i in range(50)]
        assert _roundtrip(values) == values

    def test_size_is_positive(self) -> None:
        encoder = ChimpEncoder()
        for v in [1.0, 2.0, 3.0]:
            encoder.add_value(v)
        encoder.close()
        assert encoder.get_size() > 0

    def test_compression_ratio_for_constant(self) -> None:
        """Constant values should compress very well (2 bits per value after first)."""
        encoder = ChimpEncoder()
        for _ in range(100):
            encoder.add_value(42.0)
        encoder.close()
        # 64 bits for first value + ~2 bits per remaining value + overhead
        assert encoder.get_size() < 64 + 100 * 3 + 100

    def test_alternating_values(self) -> None:
        values = [1.0, 2.0] * 20
        assert _roundtrip(values) == values

    def test_negative_zero(self) -> None:
        values = [0.0, -0.0, 0.0]
        result = _roundtrip(values)
        assert math.copysign(1, result[0]) == 1.0
        assert math.copysign(1, result[1]) == -1.0
        assert math.copysign(1, result[2]) == 1.0
