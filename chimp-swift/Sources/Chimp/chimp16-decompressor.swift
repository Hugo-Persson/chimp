import Foundation

/// Decompressor for Chimp16-encoded streams.
public struct Chimp16Decompressor {

    static let leadingRepresentation: [Int] = [0, 2, 4, 6, 8, 10, 12, 14]

    private var storedLeadingZeros: Int = 17
    private var storedVal: UInt16 = 0
    private var first: Bool = true
    private var input: InputBitStream

    public init(_ data: Data) {
        input = InputBitStream(data)
    }

    public init(_ bytes: [UInt8]) {
        input = InputBitStream(bytes)
    }

    /// Returns the next decompressed value, or nil if stream is exhausted.
    public mutating func readValue() -> UInt16? {
        if first {
            first = false
            storedVal = UInt16(input.readInt(bits: 16))
            return storedVal
        }
        return nextValue()
    }

    private mutating func nextValue() -> UInt16? {
        let bit1 = input.readBit()

        if bit1 == 1 {
            let bit2 = input.readBit()
            if bit2 == 1 {
                // Case 4: new leading zeros
                storedLeadingZeros = Self.leadingRepresentation[input.readInt(bits: 3)]
            }
            // Case 3 or 4: read significant bits using current leading zeros
            var significantBits = 16 - storedLeadingZeros
            if significantBits == 0 {
                significantBits = 16
            }
            let value = UInt16(input.readInt(bits: significantBits))
            storedVal = storedVal ^ value
            return storedVal
        }

        let bit2 = input.readBit()
        if bit2 == 1 {
            // Case 2: trailing zeros encoding
            storedLeadingZeros = Self.leadingRepresentation[input.readInt(bits: 3)]
            var significantBits = input.readInt(bits: 4)
            if significantBits == 0 {
                significantBits = 16
            }
            let trailingZeros = 16 - significantBits - storedLeadingZeros
            let value = UInt16(input.readInt(bits: significantBits)) << trailingZeros
            storedVal = storedVal ^ value
            return storedVal
        }

        // Case 1: identical value
        return storedVal
    }
}
