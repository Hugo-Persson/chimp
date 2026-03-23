"""Big-endian bit-level I/O streams for Chimp compression."""

from __future__ import annotations


class OutputBitStream:
    """Big-endian bit-level output stream over a growable byte buffer."""

    def __init__(self, initial_capacity: int = 8000) -> None:
        self._buffer: bytearray = bytearray(initial_capacity)
        self._current: int = 0
        self._free: int = 8
        self._pos: int = 0

    def _ensure_capacity(self, needed: int) -> None:
        while self._pos + needed >= len(self._buffer):
            self._buffer.extend(bytearray(len(self._buffer)))

    def _write_in_current(self, value: int, length: int) -> None:
        self._current |= (value & ((1 << length) - 1)) << (self._free - length)
        self._free -= length
        if self._free == 0:
            self._ensure_capacity(1)
            self._buffer[self._pos] = self._current & 0xFF
            self._pos += 1
            self._free = 8
            self._current = 0

    def write_bit(self, bit: bool) -> None:
        self._write_in_current(1 if bit else 0, 1)

    def write_int(self, value: int, length: int) -> None:
        if length == 0:
            return
        if length <= self._free:
            self._write_in_current(value, length)
            return

        # Fill current byte
        remaining = length - self._free
        if self._free != 0:
            self._write_in_current(value >> remaining, self._free)

        # Write full bytes
        while remaining >= 8:
            remaining -= 8
            self._ensure_capacity(1)
            self._buffer[self._pos] = (value >> remaining) & 0xFF
            self._pos += 1

        # Write remaining bits
        if remaining > 0:
            self._write_in_current(value, remaining)

    def write_long(self, value: int, length: int) -> None:
        self.write_int(value, length)

    def flush(self) -> None:
        if self._free < 8:
            self._ensure_capacity(1)
            self._buffer[self._pos] = self._current & 0xFF
            self._pos += 1
            self._current = 0
            self._free = 8

    @property
    def buffer(self) -> bytes:
        return bytes(self._buffer[: self._pos + (1 if self._free < 8 else 0)])


class InputBitStream:
    """Big-endian bit-level input stream over a byte buffer."""

    def __init__(self, data: bytes | bytearray) -> None:
        self._buffer: bytes = bytes(data)
        self._current: int = 0
        self._fill: int = 0
        self._pos: int = 0

    def _read_byte(self) -> int:
        if self._pos >= len(self._buffer):
            return 0
        b = self._buffer[self._pos]
        self._pos += 1
        return b

    def _refill(self) -> None:
        while self._fill < 16 and self._pos < len(self._buffer):
            self._current = (self._current << 8) | self._read_byte()
            self._fill += 8

    def _read_from_current(self, length: int) -> int:
        if length == 0:
            return 0
        self._fill -= length
        return (self._current >> self._fill) & ((1 << length) - 1)

    def read_bit(self) -> int:
        if self._fill == 0:
            self._current = self._read_byte()
            self._fill = 8
        return self._read_from_current(1)

    def read_int(self, length: int) -> int:
        if length == 0:
            return 0
        if self._fill < 16:
            self._refill()
        if length <= self._fill:
            return self._read_from_current(length)

        remaining = length - self._fill
        result = self._read_from_current(self._fill)

        # Read full bytes
        while remaining >= 8:
            result = (result << 8) | self._read_byte()
            remaining -= 8

        # Read remaining bits
        if remaining > 0:
            if self._fill == 0:
                self._current = self._read_byte()
                self._fill = 8
            result = (result << remaining) | self._read_from_current(remaining)

        return result

    def read_long(self, length: int) -> int:
        return self.read_int(length)

    @property
    def bytes_consumed(self) -> int:
        """Bytes consumed so far, rounded up to the next byte boundary."""
        bits_consumed = self._pos * 8 - self._fill
        return (bits_consumed + 7) // 8
