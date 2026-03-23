import Foundation

/// Chimp compressor adapted for 16-bit unsigned integer values.
///
/// Uses XOR-based compression with leading/trailing zero tracking.
public struct Chimp16Compressor {

    static let THRESHOLD = 3

    static let leadingRepresentation: [Int] = [
        0, 0, 1, 1, 2, 2, 3, 3,
        4, 4, 5, 5, 6, 6, 7, 7
    ]

    static let leadingRound: [Int] = [
        0, 0, 2, 2, 4, 4, 6, 6,
        8, 8, 10, 10, 12, 12, 14, 14
    ]

    private var storedLeadingZeros: Int = 17
    private var storedVal: UInt16 = 0
    private var first: Bool = true
    public private(set) var size: Int = 0
    private var out: OutputBitStream

    public init(capacity: Int = 5000) {
        out = OutputBitStream(capacity: capacity)
    }

    public mutating func addValue(_ value: UInt16) {
        if first {
            writeFirst(value)
        } else {
            compressValue(value)
        }
    }

    private mutating func writeFirst(_ value: UInt16) {
        first = false
        storedVal = value
        out.writeInt(Int(storedVal), bits: 16)
        size += 16
    }

    public mutating func close() {
        out.writeBit(false)
        out.flush()
    }

    private mutating func compressValue(_ value: UInt16) {
        let xor = storedVal ^ value

        if xor == 0 {
            // Case 1: identical
            out.writeBit(false)
            out.writeBit(false)
            size += 2
            storedLeadingZeros = 17
        } else {
            let leadingZeros = Int(xor.leadingZeroBitCount)
            let trailingZeros = Int(xor.trailingZeroBitCount)
            let roundedLeading = Self.leadingRound[leadingZeros]

            if trailingZeros > Self.THRESHOLD {
                // Case 2: significant trailing zeros
                let significantBits = 16 - roundedLeading - trailingZeros
                out.writeBit(false)
                out.writeBit(true)
                out.writeInt(Self.leadingRepresentation[leadingZeros], bits: 3)
                out.writeInt(significantBits, bits: 4)
                out.writeInt(Int(xor >> trailingZeros), bits: significantBits)
                size += 9 + significantBits
                storedLeadingZeros = 17
            } else if roundedLeading == storedLeadingZeros {
                // Case 3: same leading zeros
                out.writeBit(true)
                out.writeBit(false)
                let significantBits = 16 - roundedLeading
                out.writeInt(Int(xor), bits: significantBits)
                size += 2 + significantBits
            } else {
                // Case 4: different leading zeros
                storedLeadingZeros = roundedLeading
                let significantBits = 16 - roundedLeading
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
