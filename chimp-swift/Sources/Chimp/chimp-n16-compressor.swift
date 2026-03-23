import Foundation

/// ChimpN compressor adapted for 16-bit values with a window of N previous values.
///
/// Uses a hash-based index to find the best matching previous value for XOR compression.
public struct ChimpN16Compressor {

    static let leadingRepresentation: [Int] = [
        0, 0, 1, 1, 2, 2, 3, 3,
        4, 4, 5, 5, 6, 6, 7, 7
    ]

    static let leadingRound: [Int] = [
        0, 0, 2, 2, 4, 4, 6, 6,
        8, 8, 10, 10, 12, 12, 14, 14
    ]

    private var storedLeadingZeros: Int = 17
    private var storedValues: [UInt16]
    private var first: Bool = true
    public private(set) var size: Int = 0
    private let previousValues: Int
    private let previousValuesLog2: Int
    private let threshold: Int
    private let setLsb: Int
    private var indices: [Int]
    private var index: Int = 0
    private var current: Int = 0
    private var out: OutputBitStream

    public init(previousValues: Int, capacity: Int = 5000) {
        self.previousValues = previousValues
        self.previousValuesLog2 = Int(log2(Double(previousValues)))
        self.threshold = 3 + previousValuesLog2
        self.setLsb = (1 << (threshold + 1)) - 1
        self.indices = [Int](repeating: 0, count: 1 << (threshold + 1))
        self.storedValues = [UInt16](repeating: 0, count: previousValues)
        self.out = OutputBitStream(capacity: capacity)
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
        storedValues[current] = value
        out.writeInt(Int(value), bits: 16)
        indices[Int(value) & setLsb] = index
        size += 16
    }

    public mutating func close() {
        out.writeBit(false)
        out.flush()
    }

    private mutating func compressValue(_ value: UInt16) {
        let key = Int(value) & setLsb
        let xor: UInt16
        let previousIndex: Int
        let trailingZeros: Int
        let currIndex = indices[key]

        if (index - currIndex) < previousValues {
            let tempXor = value ^ storedValues[currIndex % previousValues]
            let tempTrailing = Int(tempXor.trailingZeroBitCount)

            if tempTrailing > threshold {
                previousIndex = currIndex % previousValues
                xor = tempXor
                trailingZeros = tempTrailing
            } else {
                let prevIdx = index % previousValues
                let prevXor = storedValues[prevIdx] ^ value
                previousIndex = prevIdx
                xor = prevXor
                trailingZeros = Int(prevXor.trailingZeroBitCount)
            }
        } else {
            let prevIdx = index % previousValues
            let prevXor = storedValues[prevIdx] ^ value
            previousIndex = prevIdx
            xor = prevXor
            trailingZeros = Int(prevXor.trailingZeroBitCount)
        }

        if xor == 0 {
            // Case 1: identical
            out.writeBit(false)
            out.writeBit(false)
            out.writeInt(previousIndex, bits: previousValuesLog2)
            size += 2 + previousValuesLog2
            storedLeadingZeros = 17
        } else {
            let leadingZeros = Int(xor.leadingZeroBitCount)
            let roundedLeading = Self.leadingRound[leadingZeros]

            if trailingZeros > threshold {
                // Case 2: significant trailing zeros — use indexed reference
                // Bit layout: [0][1+previousIndex (log2+1 bits)][leadingRep (3 bits)][significantBits (4 bits)]
                let significantBits = 16 - roundedLeading - trailingZeros
                let header = ((previousValues + previousIndex) << 7)
                    | (Self.leadingRepresentation[leadingZeros] << 4)
                    | significantBits
                out.writeInt(header, bits: previousValuesLog2 + 9)
                out.writeInt(Int(xor >> trailingZeros), bits: significantBits)
                size += previousValuesLog2 + 9 + significantBits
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

        current = (current + 1) % previousValues
        storedValues[current] = value
        index += 1
        indices[key] = index
    }

    public func getOutput() -> [UInt8] {
        return out.buffer
    }

    public mutating func toData() -> Data {
        return out.toData()
    }
}
