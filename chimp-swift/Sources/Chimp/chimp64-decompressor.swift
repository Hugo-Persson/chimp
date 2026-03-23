import Foundation

/// Decompressor for Chimp64-encoded streams.
public struct Chimp64Decompressor {

    static let leadingRepresentation: [Int] = [0, 8, 12, 16, 18, 20, 22, 24]

    private var storedLeadingZeros: Int = 65
    private var storedTrailingZeros: Int = 0
    private var storedVal: UInt64 = 0
    private var first: Bool = true
    private var input: InputBitStream

    public init(_ data: Data) {
        input = InputBitStream(data)
    }

    public init(_ bytes: [UInt8]) {
        input = InputBitStream(bytes)
    }

    public mutating func readValue() -> UInt64? {
        if first {
            first = false
            storedVal = readUInt64(bits: 64)
            return storedVal
        }
        return nextValue()
    }

    private mutating func nextValue() -> UInt64? {
        let flag = (input.readBit() << 1) | input.readBit()

        switch flag {
        case 3:
            // New leading zeros
            storedLeadingZeros = Self.leadingRepresentation[input.readInt(bits: 3)]
            var significantBits = 64 - storedLeadingZeros
            if significantBits == 0 { significantBits = 64 }
            let value = readUInt64(bits: significantBits)
            storedVal = storedVal ^ value
            return storedVal

        case 2:
            // Same leading zeros
            var significantBits = 64 - storedLeadingZeros
            if significantBits == 0 { significantBits = 64 }
            let value = readUInt64(bits: significantBits)
            storedVal = storedVal ^ value
            return storedVal

        case 1:
            // Trailing zeros encoding
            storedLeadingZeros = Self.leadingRepresentation[input.readInt(bits: 3)]
            var significantBits = input.readInt(bits: 6)
            if significantBits == 0 { significantBits = 64 }
            storedTrailingZeros = 64 - significantBits - storedLeadingZeros
            let value = readUInt64(bits: significantBits) << storedTrailingZeros
            storedVal = storedVal ^ value
            return storedVal

        default:
            // Identical value
            return storedVal
        }
    }

    private mutating func readUInt64(bits: Int) -> UInt64 {
        if bits <= 32 {
            return UInt64(input.readInt(bits: bits))
        }
        let high = UInt64(input.readInt(bits: bits - 32)) << 32
        let low = UInt64(input.readInt(bits: 32))
        return high | low
    }
}
