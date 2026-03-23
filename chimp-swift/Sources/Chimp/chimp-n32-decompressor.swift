import Foundation

/// Decompressor for ChimpN32-encoded streams.
public struct ChimpN32Decompressor {

    static let leadingRepresentation: [Int] = [0, 8, 12, 16, 18, 20, 22, 24]

    private var storedLeadingZeros: Int = 33
    private var storedVal: UInt32 = 0
    private var storedValues: [UInt32]
    private var current: Int = 0
    private var first: Bool = true
    private var input: InputBitStream
    private let previousValues: Int
    private let previousValuesLog2: Int

    public init(_ data: Data, previousValues: Int) {
        self.previousValues = previousValues
        self.previousValuesLog2 = Int(log2(Double(previousValues)))
        self.storedValues = [UInt32](repeating: 0, count: previousValues)
        self.input = InputBitStream(data)
    }

    public init(_ bytes: [UInt8], previousValues: Int) {
        self.previousValues = previousValues
        self.previousValuesLog2 = Int(log2(Double(previousValues)))
        self.storedValues = [UInt32](repeating: 0, count: previousValues)
        self.input = InputBitStream(bytes)
    }

    public mutating func readValue() -> UInt32? {
        if first {
            first = false
            storedVal = readUInt32(bits: 32)
            storedValues[current] = storedVal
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
            current = (current + 1) % previousValues
            storedValues[current] = storedVal
            return storedVal
        }

        let bit2 = input.readBit()
        if bit2 == 1 {
            let fill = previousValuesLog2 + 8
            let temp = input.readInt(bits: fill)
            var shift = fill
            shift -= previousValuesLog2
            let refIndex = (temp >> shift) & ((1 << previousValuesLog2) - 1)
            shift -= 3
            storedLeadingZeros = Self.leadingRepresentation[(temp >> shift) & 7]
            shift -= 5
            var significantBits = (temp >> shift) & 0x1F
            storedVal = storedValues[refIndex]
            if significantBits == 0 {
                significantBits = 32
            }
            let trailingZeros = 32 - significantBits - storedLeadingZeros
            let value = readUInt32(bits: significantBits) << trailingZeros
            storedVal = storedVal ^ value
            current = (current + 1) % previousValues
            storedValues[current] = storedVal
            return storedVal
        }

        let refIndex = input.readInt(bits: previousValuesLog2)
        storedVal = storedValues[refIndex]
        current = (current + 1) % previousValues
        storedValues[current] = storedVal
        return storedVal
    }

    private mutating func readUInt32(bits: Int) -> UInt32 {
        if bits <= 16 {
            return UInt32(input.readInt(bits: bits))
        }
        let high = UInt32(input.readInt(bits: bits - 16)) << 16
        let low = UInt32(input.readInt(bits: 16))
        return high | low
    }
}
