import Foundation

/// Chimp compressor for 32-bit values (used for Float encoding).
///
/// Direct port of the Java Chimp32 algorithm with 32-bit leading zero tables.
public struct Chimp32Compressor {

    static let THRESHOLD = 5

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

    private var storedLeadingZeros: Int = 33
    private var storedVal: UInt32 = 0
    private var first: Bool = true
    public private(set) var size: Int = 0
    private var out: OutputBitStream

    public init(capacity: Int = 5000) {
        out = OutputBitStream(capacity: capacity)
    }

    public mutating func addValue(_ value: UInt32) {
        if first {
            writeFirst(value)
        } else {
            compressValue(value)
        }
    }

    private mutating func writeFirst(_ value: UInt32) {
        first = false
        storedVal = value
        out.writeInt(Int(storedVal), bits: 32)
        size += 32
    }

    public mutating func close() {
        out.writeBit(false)
        out.flush()
    }

    private mutating func compressValue(_ value: UInt32) {
        let xor = storedVal ^ value

        if xor == 0 {
            out.writeBit(false)
            out.writeBit(false)
            size += 2
            storedLeadingZeros = 33
        } else {
            let leadingZeros = Int(xor.leadingZeroBitCount)
            let trailingZeros = Int(xor.trailingZeroBitCount)
            let roundedLeading = Self.leadingRound[leadingZeros]

            if trailingZeros > Self.THRESHOLD {
                let significantBits = 32 - roundedLeading - trailingZeros
                out.writeBit(false)
                out.writeBit(true)
                out.writeInt(Self.leadingRepresentation[leadingZeros], bits: 3)
                out.writeInt(significantBits, bits: 5)
                out.writeInt(Int(xor >> trailingZeros), bits: significantBits)
                size += 10 + significantBits
                storedLeadingZeros = 33
            } else if roundedLeading == storedLeadingZeros {
                out.writeBit(true)
                out.writeBit(false)
                let significantBits = 32 - roundedLeading
                out.writeInt(Int(xor), bits: significantBits)
                size += 2 + significantBits
            } else {
                storedLeadingZeros = roundedLeading
                let significantBits = 32 - roundedLeading
                out.writeInt(24 + Self.leadingRepresentation[leadingZeros], bits: 5)
                out.writeInt(Int(xor), bits: significantBits)
                size += 5 + significantBits
            }
        }
        storedVal = value
    }

    public func getOutput() -> [UInt8] {
        return out.buffer
    }

    public mutating func toData() -> Data {
        return out.toData()
    }
}
