"""Tests for 32-bit Chimp encoder/decoder."""

import struct

from chimp_encoding.chimp32 import Chimp32Decoder, Chimp32Encoder


def _to_float32(value: float) -> float:
    """Ensure value is representable as a 32-bit float."""
    return struct.unpack(">f", struct.pack(">f", value))[0]


def _roundtrip(values: list[float]) -> list[float]:
    encoder = Chimp32Encoder()
    for v in values:
        encoder.add_value(v)
    encoder.close()
    decoder = Chimp32Decoder(encoder.get_bytes())
    return decoder.get_values()


class TestChimp32Roundtrip:
    def test_single_value(self) -> None:
        v = _to_float32(42.0)
        assert _roundtrip([v]) == [v]

    def test_identical_values(self) -> None:
        v = _to_float32(3.14)
        values = [v] * 10
        assert _roundtrip(values) == values

    def test_similar_values(self) -> None:
        values = [_to_float32(x) for x in [23.5, 23.6, 23.4, 24.0, 22.9]]
        assert _roundtrip(values) == values

    def test_zero(self) -> None:
        assert _roundtrip([0.0]) == [0.0]

    def test_negative_values(self) -> None:
        values = [_to_float32(x) for x in [-1.0, -2.5, -100.123, -0.001]]
        assert _roundtrip(values) == values

    def test_large_values(self) -> None:
        values = [_to_float32(x) for x in [1e20, 1e30, 1e-20, 1e-30]]
        assert _roundtrip(values) == values

    def test_infinity(self) -> None:
        values = [float("inf"), float("-inf")]
        assert _roundtrip(values) == values

    def test_temperature_like_data(self) -> None:
        values = [_to_float32(20.0 + i * 0.1) for i in range(20)]
        assert _roundtrip(values) == values

    def test_longer_sequence(self) -> None:
        values = [_to_float32(float(i) * 0.1) for i in range(200)]
        assert _roundtrip(values) == values

    def test_integers_as_floats(self) -> None:
        values = [_to_float32(float(i)) for i in range(50)]
        assert _roundtrip(values) == values

    def test_size_is_positive(self) -> None:
        encoder = Chimp32Encoder()
        for v in [1.0, 2.0, 3.0]:
            encoder.add_value(v)
        encoder.close()
        assert encoder.get_size() > 0

    def test_compression_ratio_for_constant(self) -> None:
        encoder = Chimp32Encoder()
        for _ in range(100):
            encoder.add_value(_to_float32(42.0))
        encoder.close()
        assert encoder.get_size() < 32 + 100 * 3 + 100

    def test_alternating_values(self) -> None:
        values = [_to_float32(1.0), _to_float32(2.0)] * 20
        assert _roundtrip(values) == values
