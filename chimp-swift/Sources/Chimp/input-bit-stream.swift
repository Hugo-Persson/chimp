import Foundation

/// Big-endian bit stream reader.
struct InputBitStream {
    private let buffer: [UInt8]
    private var currentByte: Int = 0
    private var bitsAvailable: Int = 0
    private var pos: Int = 0

    init(_ data: Data) {
        self.buffer = [UInt8](data)
    }

    init(_ bytes: [UInt8]) {
        self.buffer = bytes
    }

    private mutating func readByte() -> Int {
        let byte = Int(buffer[pos])
        pos += 1
        return byte
    }

    mutating func readBit() -> Int {
        if bitsAvailable == 0 {
            currentByte = readByte()
            bitsAvailable = 8
        }
        bitsAvailable -= 1
        return (currentByte >> bitsAvailable) & 1
    }

    /// Reads `bits` bits and returns them as an Int (lower bits, MSB first).
    mutating func readInt(bits: Int) -> Int {
        guard bits > 0 else { return 0 }

        var result = 0
        var remaining = bits

        if bitsAvailable > 0 {
            if remaining <= bitsAvailable {
                bitsAvailable -= remaining
                return (currentByte >> bitsAvailable) & ((1 << remaining) - 1)
            }
            remaining -= bitsAvailable
            result = currentByte & ((1 << bitsAvailable) - 1)
            bitsAvailable = 0
        }

        while remaining >= 8 {
            result = (result << 8) | readByte()
            remaining -= 8
        }

        if remaining > 0 {
            currentByte = readByte()
            bitsAvailable = 8 - remaining
            result = (result << remaining) | ((currentByte >> bitsAvailable) & ((1 << remaining) - 1))
        }

        return result
    }
}
