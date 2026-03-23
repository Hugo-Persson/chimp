import Foundation

/// Chimp compressor for 64-bit values (used for Double encoding).
///
/// Direct port of the Java Chimp algorithm for double-precision values.
public struct Chimp64Compressor {

    static let THRESHOLD = 6

    static let leadingRepresentation: [Int] = [
        0, 0, 0, 0, 0, 0, 0, 0,
        1, 1, 1, 1, 2, 2, 2, 2,
        3, 3, 4, 4, 5, 5, 6, 6,
        7, 7, 7, 7, 7, 7, 7, 7,
        7, 7, 7, 7, 7, 7, 7, 7,
        7, 7, 7, 7, 7, 7, 7, 7,
        7, 7, 7, 7, 7, 7, 7, 7,
        7, 7, 7, 7, 7, 7, 7, 7
    ]

    static let leadingRound: [Int] = [
        0, 0, 0, 0, 0, 0, 0, 0,
        8, 8, 8, 8, 12, 12, 12, 12,
        16, 16, 18, 18, 20, 20, 22, 22,
        24, 24, 24, 24, 24, 24, 24, 24,
        24, 24, 24, 24, 24, 24, 24, 24,
        24, 24, 24, 24, 24, 24, 24, 24,
        24, 24, 24, 24, 24, 24, 24, 24,
        24, 24, 24, 24, 24, 24, 24, 24
    ]

    private var storedLeadingZeros: Int = 65
    private var storedVal: UInt64 = 0
    private var first: Bool = true
    public private(set) var size: Int = 0
    private var out: OutputBitStream

    public init(capacity: Int = 8000) {
        out = OutputBitStream(capacity: capacity)
    }

    public mutating func addValue(_ value: UInt64) {
        if first {
            writeFirst(value)
        } else {
            compressValue(value)
        }
    }

    private mutating func writeFirst(_ value: UInt64) {
        first = false
        storedVal = value
        out.writeInt(Int(storedVal >> 32), bits: 32)
        out.writeInt(Int(storedVal & 0xFFFFFFFF), bits: 32)
        size += 64
    }

    public mutating func close() {
        out.writeBit(false)
        out.flush()
    }

    private mutating func compressValue(_ value: UInt64) {
        let xor = storedVal ^ value

        if xor == 0 {
            out.writeBit(false)
            out.writeBit(false)
            size += 2
            storedLeadingZeros = 65
        } else {
            let leadingZeros = Int(xor.leadingZeroBitCount)
            let trailingZeros = Int(xor.trailingZeroBitCount)
            let roundedLeading = Self.leadingRound[leadingZeros]

            if trailingZeros > Self.THRESHOLD {
                let significantBits = 64 - roundedLeading - trailingZeros
                out.writeBit(false)
                out.writeBit(true)
                out.writeInt(Self.leadingRepresentation[leadingZeros], bits: 3)
                out.writeInt(significantBits, bits: 6)
                out.writeInt(Int(bitPattern: UInt(xor >> trailingZeros)), bits: significantBits)
                size += 11 + significantBits
                storedLeadingZeros = 65
            } else if roundedLeading == storedLeadingZeros {
                out.writeBit(true)
                out.writeBit(false)
                let significantBits = 64 - roundedLeading
                writeXor(xor, bits: significantBits)
                size += 2 + significantBits
            } else {
                storedLeadingZeros = roundedLeading
                let significantBits = 64 - roundedLeading
                out.writeBit(true)
                out.writeBit(true)
                out.writeInt(Self.leadingRepresentation[leadingZeros], bits: 3)
                writeXor(xor, bits: significantBits)
                size += 5 + significantBits
            }
        }
        storedVal = value
    }

    private mutating func writeXor(_ value: UInt64, bits: Int) {
        if bits <= 32 {
            out.writeInt(Int(bitPattern: UInt(value)), bits: bits)
        } else {
            out.writeInt(Int(value >> 32), bits: bits - 32)
            out.writeInt(Int(value & 0xFFFFFFFF), bits: 32)
        }
    }

    public func getOutput() -> [UInt8] {
        return out.buffer
    }

    public mutating func toData() -> Data {
        return out.toData()
    }
}
