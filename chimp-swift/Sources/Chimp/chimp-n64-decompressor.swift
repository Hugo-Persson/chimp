import Foundation

/// Decompressor for ChimpN64-encoded streams.
public struct ChimpN64Decompressor {

    static let leadingRepresentation: [Int] = [0, 8, 12, 16, 18, 20, 22, 24]

    private var storedLeadingZeros: Int = 65
    private var storedTrailingZeros: Int = 0
    private var storedVal: UInt64 = 0
    private var storedValues: [UInt64]
    private var current: Int = 0
    private var first: Bool = true
    private var input: InputBitStream
    private let previousValues: Int
    private let previousValuesLog2: Int
    private let initialFill: Int

    public init(_ data: Data, previousValues: Int) {
        self.previousValues = previousValues
        self.previousValuesLog2 = Int(log2(Double(previousValues)))
        self.initialFill = previousValuesLog2 + 9
        self.storedValues = [UInt64](repeating: 0, count: previousValues)
        self.input = InputBitStream(data)
    }

    public init(_ bytes: [UInt8], previousValues: Int) {
        self.previousValues = previousValues
        self.previousValuesLog2 = Int(log2(Double(previousValues)))
        self.initialFill = previousValuesLog2 + 9
        self.storedValues = [UInt64](repeating: 0, count: previousValues)
        self.input = InputBitStream(bytes)
    }

    public mutating func readValue() -> UInt64? {
        if first {
            first = false
            storedVal = readUInt64(bits: 64)
            storedValues[current] = storedVal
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
            let value = readUInt64(bits: 64 - storedLeadingZeros)
            storedVal = storedVal ^ value
            current = (current + 1) % previousValues
            storedValues[current] = storedVal
            return storedVal

        case 2:
            // Same leading zeros
            let value = readUInt64(bits: 64 - storedLeadingZeros)
            storedVal = storedVal ^ value
            current = (current + 1) % previousValues
            storedValues[current] = storedVal
            return storedVal

        case 1:
            // Trailing zeros with indexed reference
            let temp = input.readInt(bits: initialFill)
            var shift = initialFill
            shift -= previousValuesLog2
            let refIndex = (temp >> shift) & ((1 << previousValuesLog2) - 1)
            shift -= 3
            storedLeadingZeros = Self.leadingRepresentation[(temp >> shift) & 7]
            shift -= 6
            var significantBits = (temp >> shift) & 0x3F
            storedVal = storedValues[refIndex]
            if significantBits == 0 { significantBits = 64 }
            storedTrailingZeros = 64 - significantBits - storedLeadingZeros
            let value = readUInt64(bits: significantBits) << storedTrailingZeros
            storedVal = storedVal ^ value
            current = (current + 1) % previousValues
            storedValues[current] = storedVal
            return storedVal

        default:
            // Identical — read index
            let refIndex = input.readInt(bits: previousValuesLog2)
            storedVal = storedValues[refIndex]
            current = (current + 1) % previousValues
            storedValues[current] = storedVal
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
