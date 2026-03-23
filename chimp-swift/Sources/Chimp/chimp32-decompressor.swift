import Foundation

/// Decompressor for Chimp32-encoded streams.
public struct Chimp32Decompressor {

    static let leadingRepresentation: [Int] = [0, 8, 12, 16, 18, 20, 22, 24]

    private var storedLeadingZeros: Int = 33
    private var storedVal: UInt32 = 0
    private var first: Bool = true
    private var input: InputBitStream

    public init(_ data: Data) {
        input = InputBitStream(data)
    }

    public init(_ bytes: [UInt8]) {
        input = InputBitStream(bytes)
    }

    public mutating func readValue() -> UInt32? {
        if first {
            first = false
            let high = UInt32(input.readInt(bits: 16)) << 16
            let low = UInt32(input.readInt(bits: 16))
            storedVal = high | low
            return storedVal
        }
        return nextValue()
    }

    private mutating func nextValue() -> UInt32? {
        let bit1 = input.readBit()

        if bit1 == 1 {
            let bit2 = input.readBit()
            if bit2 == 1 {
                storedLeadingZeros = Self.leadingRepresentation[input.readInt(bits: 3)]
            }
            var significantBits = 32 - storedLeadingZeros
            if significantBits == 0 {
                significantBits = 32
            }
            let value = readUInt32(bits: significantBits)
            storedVal = storedVal ^ value
            return storedVal
        }

        let bit2 = input.readBit()
        if bit2 == 1 {
            storedLeadingZeros = Self.leadingRepresentation[input.readInt(bits: 3)]
            var significantBits = input.readInt(bits: 5)
            if significantBits == 0 {
                significantBits = 32
            }
            let trailingZeros = 32 - significantBits - storedLeadingZeros
            let value = readUInt32(bits: significantBits) << trailingZeros
            storedVal = storedVal ^ value
            return storedVal
        }

        return storedVal
    }

    /// Reads up to 32 bits into a UInt32, handling values that exceed Int bit width.
    private mutating func readUInt32(bits: Int) -> UInt32 {
        if bits <= 16 {
            return UInt32(input.readInt(bits: bits))
        }
        let high = UInt32(input.readInt(bits: bits - 16)) << 16
        let low = UInt32(input.readInt(bits: 16))
        return high | low
    }
}
