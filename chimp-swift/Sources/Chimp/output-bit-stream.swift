import Foundation

/// Big-endian bit stream writer that packs bits into a byte buffer.
struct OutputBitStream {
    var buffer: [UInt8]
    private var currentByte: Int = 0
    private var freeBits: Int = 8
    private var pos: Int = 0

    init(capacity: Int) {
        buffer = [UInt8](repeating: 0, count: capacity)
    }

    /// Writes bits into the current byte, flushing when full.
    private mutating func writeInCurrent(_ value: Int, _ bits: Int) {
        currentByte |= (value & ((1 << bits) - 1)) << (freeBits - bits)
        freeBits -= bits
        if freeBits == 0 {
            buffer[pos] = UInt8(currentByte & 0xFF)
            pos += 1
            currentByte = 0
            freeBits = 8
        }
    }

    private mutating func writeByte(_ b: Int) {
        buffer[pos] = UInt8(b & 0xFF)
        pos += 1
    }

    mutating func writeBit(_ bit: Bool) {
        writeInCurrent(bit ? 1 : 0, 1)
    }

    /// Writes the lower `bits` bits of `value`, most significant bit first.
    ///
    /// Mirrors the Java OutputBitStream.writeInt algorithm:
    /// 1. Write top `freeBits` bits into current byte
    /// 2. Pre-write bottom `queue` bits into the bit buffer (dirty trick)
    /// 3. Write middle whole bytes directly
    mutating func writeInt(_ value: Int, bits: Int) {
        guard bits > 0 else { return }

        if bits <= freeBits {
            writeInCurrent(value, bits)
            return
        }

        var i = bits - freeBits
        let queue = i & 7

        // Write top bits
        if freeBits != 0 {
            writeInCurrent(value >> i, freeBits)
        }

        // Pre-write bottom `queue` bits into the bit buffer
        var x = value
        if queue != 0 {
            i -= queue
            writeInCurrent(x, queue)
            x >>= queue
        }

        // Write middle whole bytes (from high to low)
        if i == 64 { writeByte((x >> 56) & 0xFF) }
        if i > 55 { writeByte((x >> 48) & 0xFF) }
        if i > 47 { writeByte((x >> 40) & 0xFF) }
        if i > 39 { writeByte((x >> 32) & 0xFF) }
        if i == 32 || i > 31 { writeByte((x >> 24) & 0xFF) }
        if i > 23 { writeByte((x >> 16) & 0xFF) }
        if i > 15 { writeByte((x >> 8) & 0xFF) }
        if i > 7 { writeByte(x & 0xFF) }
    }

    /// Aligns to byte boundary.
    mutating func flush() {
        if freeBits != 8 {
            buffer[pos] = UInt8(currentByte & 0xFF)
            pos += 1
            currentByte = 0
            freeBits = 8
        }
    }

    /// Returns the written bytes as Data.
    mutating func toData() -> Data {
        flush()
        return Data(buffer[0..<pos])
    }
}
