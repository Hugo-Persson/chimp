import Foundation

/// ChimpN compressor for 32-bit values with a window of N previous values.
///
/// Direct port of the Java ChimpN32 algorithm.
public struct ChimpN32Compressor {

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
    private var storedValues: [UInt32]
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
        self.threshold = 5 + previousValuesLog2
        self.setLsb = (1 << (threshold + 1)) - 1
        self.indices = [Int](repeating: 0, count: 1 << (threshold + 1))
        self.storedValues = [UInt32](repeating: 0, count: previousValues)
        self.out = OutputBitStream(capacity: capacity)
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
        storedValues[current] = value
        out.writeInt(Int(value >> 16), bits: 16)
        out.writeInt(Int(value & 0xFFFF), bits: 16)
        indices[Int(value) & setLsb] = index
        size += 32
    }

    public mutating func close() {
        out.writeBit(false)
        out.flush()
    }

    private mutating func compressValue(_ value: UInt32) {
        let key = Int(value) & setLsb
        let xor: UInt32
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
            out.writeBit(false)
            out.writeBit(false)
            out.writeInt(previousIndex, bits: previousValuesLog2)
            size += 2 + previousValuesLog2
            storedLeadingZeros = 33
        } else {
            let leadingZeros = Int(xor.leadingZeroBitCount)
            let roundedLeading = Self.leadingRound[leadingZeros]

            if trailingZeros > threshold {
                let significantBits = 32 - roundedLeading - trailingZeros
                let header = ((previousValues + previousIndex) << 8)
                    | (Self.leadingRepresentation[leadingZeros] << 5)
                    | significantBits
                out.writeInt(header, bits: previousValuesLog2 + 10)
                out.writeInt(Int(xor >> trailingZeros), bits: significantBits)
                size += previousValuesLog2 + 10 + significantBits
                storedLeadingZeros = 33
            } else if roundedLeading == storedLeadingZeros {
                out.writeBit(true)
                out.writeBit(false)
                let significantBits = 32 - roundedLeading
                writeXor(xor, bits: significantBits)
                size += 2 + significantBits
            } else {
                storedLeadingZeros = roundedLeading
                let significantBits = 32 - roundedLeading
                out.writeInt(24 + Self.leadingRepresentation[leadingZeros], bits: 5)
                writeXor(xor, bits: significantBits)
                size += 5 + significantBits
            }
        }

        current = (current + 1) % previousValues
        storedValues[current] = value
        index += 1
        indices[key] = index
    }

    /// Writes up to 32 bits of a UInt32 XOR value.
    private mutating func writeXor(_ value: UInt32, bits: Int) {
        if bits <= 16 {
            out.writeInt(Int(value), bits: bits)
        } else {
            out.writeInt(Int(value >> 16), bits: bits - 16)
            out.writeInt(Int(value & 0xFFFF), bits: 16)
        }
    }

    public func getOutput() -> [UInt8] {
        return out.buffer
    }

    public mutating func toData() -> Data {
        return out.toData()
    }
}
