"""Tests for 64-bit ChimpN encoder/decoder."""

import math

from chimp_encoding.chimp_n import ChimpNDecoder, ChimpNEncoder


def _roundtrip(values: list[float], previous_values: int = 128) -> list[float]:
    encoder = ChimpNEncoder(previous_values)
    for v in values:
        encoder.add_value(v)
    encoder.close()
    decoder = ChimpNDecoder(encoder.get_bytes(), previous_values)
    return decoder.get_values()


class TestChimpNRoundtrip:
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

    def test_large_values(self) -> None:
        values = [1e100, 1e200, 1e-100, 1e-200]
        assert _roundtrip(values) == values

    def test_infinity(self) -> None:
        values = [float("inf"), float("-inf")]
        assert _roundtrip(values) == values

    def test_temperature_like_data(self) -> None:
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

    def test_periodic_data(self) -> None:
        """Periodic patterns should benefit from history matching."""
        base = [1.0, 2.0, 3.0, 4.0, 5.0]
        values = base * 20
        assert _roundtrip(values) == values

    def test_n_64(self) -> None:
        values = [float(i) * 0.1 for i in range(100)]
        assert _roundtrip(values, previous_values=64) == values

    def test_n_32(self) -> None:
        values = [float(i) * 0.1 for i in range(100)]
        assert _roundtrip(values, previous_values=32) == values

    def test_integers_as_doubles(self) -> None:
        values = [float(i) for i in range(50)]
        assert _roundtrip(values) == values

    def test_size_is_positive(self) -> None:
        encoder = ChimpNEncoder(128)
        for v in [1.0, 2.0, 3.0]:
            encoder.add_value(v)
        encoder.close()
        assert encoder.get_size() > 0

    def test_negative_zero(self) -> None:
        values = [0.0, -0.0, 0.0]
        result = _roundtrip(values)
        assert math.copysign(1, result[0]) == 1.0
        assert math.copysign(1, result[1]) == -1.0
        assert math.copysign(1, result[2]) == 1.0

    def test_slowly_changing_data(self) -> None:
        """Slowly changing data with small deltas."""
        values = [100.0 + i * 0.001 for i in range(300)]
        assert _roundtrip(values) == values

    def test_rapidly_changing_data(self) -> None:
        """Rapidly changing data."""
        import random

        random.seed(42)
        values = [random.uniform(-1000, 1000) for _ in range(200)]
        assert _roundtrip(values) == values

    def test_alternating_values(self) -> None:
        values = [1.0, 2.0] * 50
        assert _roundtrip(values) == values
