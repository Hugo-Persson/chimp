import Foundation

/// Decompressor for ChimpN16-encoded streams.
public struct ChimpN16Decompressor {

    static let leadingRepresentation: [Int] = [0, 2, 4, 6, 8, 10, 12, 14]

    private var storedLeadingZeros: Int = 17
    private var storedVal: UInt16 = 0
    private var storedValues: [UInt16]
    private var current: Int = 0
    private var first: Bool = true
    private var input: InputBitStream
    private let previousValues: Int
    private let previousValuesLog2: Int

    public init(_ data: Data, previousValues: Int) {
        self.previousValues = previousValues
        self.previousValuesLog2 = Int(log2(Double(previousValues)))
        self.storedValues = [UInt16](repeating: 0, count: previousValues)
        self.input = InputBitStream(data)
    }

    public init(_ bytes: [UInt8], previousValues: Int) {
        self.previousValues = previousValues
        self.previousValuesLog2 = Int(log2(Double(previousValues)))
        self.storedValues = [UInt16](repeating: 0, count: previousValues)
        self.input = InputBitStream(bytes)
    }

    public mutating func readValue() -> UInt16? {
        if first {
            first = false
            storedVal = UInt16(input.readInt(bits: 16))
            storedValues[current] = storedVal
            return storedVal
        }
        return nextValue()
    }

    private mutating func nextValue() -> UInt16? {
        let bit1 = input.readBit()

        if bit1 == 1 {
            // Case 3 or 4
            let bit2 = input.readBit()
            if bit2 == 1 {
                // Case 4: new leading zeros
                storedLeadingZeros = Self.leadingRepresentation[input.readInt(bits: 3)]
            }
            var significantBits = 16 - storedLeadingZeros
            if significantBits == 0 {
                significantBits = 16
            }
            let value = UInt16(input.readInt(bits: significantBits))
            storedVal = storedVal ^ value
            current = (current + 1) % previousValues
            storedValues[current] = storedVal
            return storedVal
        }

        let bit2 = input.readBit()
        if bit2 == 1 {
            // Case 2: trailing zeros with indexed reference
            let fill = previousValuesLog2 + 7
            let temp = input.readInt(bits: fill)
            var shift = fill
            shift -= previousValuesLog2
            let refIndex = (temp >> shift) & ((1 << previousValuesLog2) - 1)
            shift -= 3
            storedLeadingZeros = Self.leadingRepresentation[(temp >> shift) & 7]
            shift -= 4
            var significantBits = (temp >> shift) & 0xF
            storedVal = storedValues[refIndex]
            if significantBits == 0 {
                significantBits = 16
            }
            let trailingZeros = 16 - significantBits - storedLeadingZeros
            let value = UInt16(input.readInt(bits: significantBits)) << trailingZeros
            storedVal = storedVal ^ value
            current = (current + 1) % previousValues
            storedValues[current] = storedVal
            return storedVal
        }

        // Case 1: identical — read index
        let refIndex = input.readInt(bits: previousValuesLog2)
        storedVal = storedValues[refIndex]
        current = (current + 1) % previousValues
        storedValues[current] = storedVal
        return storedVal
    }
}
