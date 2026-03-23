import Foundation

/// ChimpN compressor for 64-bit values with a window of N previous values.
///
/// Direct port of the Java ChimpN algorithm for double-precision values.
public struct ChimpN64Compressor {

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

    private var storedLeadingZeros: Int = 65
    private var storedValues: [UInt64]
    private var first: Bool = true
    public private(set) var size: Int = 0
    private let previousValues: Int
    private let previousValuesLog2: Int
    private let threshold: Int
    private let setLsb: Int
    private var indices: [Int]
    private var index: Int = 0
    private var current: Int = 0
    private let flagZeroSize: Int
    private let flagOneSize: Int
    private var out: OutputBitStream

    public init(previousValues: Int, capacity: Int = 8000) {
        self.previousValues = previousValues
        self.previousValuesLog2 = Int(log2(Double(previousValues)))
        self.threshold = 6 + previousValuesLog2
        self.setLsb = (1 << (threshold + 1)) - 1
        self.indices = [Int](repeating: 0, count: 1 << (threshold + 1))
        self.storedValues = [UInt64](repeating: 0, count: previousValues)
        self.flagZeroSize = previousValuesLog2 + 2
        self.flagOneSize = previousValuesLog2 + 11
        self.out = OutputBitStream(capacity: capacity)
    }

    public mutating func addValue(_ value: UInt64) {
        if first {
            writeFirst(value)
        } else {
            compressValue(value)
        }
    }

    private mutating func writeFirst(_ value: UInt64) {
        first = false
        storedValues[current] = value
        out.writeInt(Int(value >> 32), bits: 32)
        out.writeInt(Int(value & 0xFFFFFFFF), bits: 32)
        indices[Int(bitPattern: UInt(value)) & setLsb] = index
        size += 64
    }

    public mutating func close() {
        out.writeBit(false)
        out.flush()
    }

    private mutating func compressValue(_ value: UInt64) {
        let key = Int(bitPattern: UInt(value)) & setLsb
        let xor: UInt64
        let previousIndex: Int
        var trailingZeros: Int = 0
        let currIndex = indices[key]

        if (index - currIndex) < previousValues {
            let tempXor = value ^ storedValues[currIndex % previousValues]
            trailingZeros = Int(tempXor.trailingZeroBitCount)
            if trailingZeros > threshold {
                previousIndex = currIndex % previousValues
                xor = tempXor
            } else {
                let prevIdx = index % previousValues
                previousIndex = prevIdx
                xor = storedValues[prevIdx] ^ value
            }
        } else {
            let prevIdx = index % previousValues
            previousIndex = prevIdx
            xor = storedValues[prevIdx] ^ value
        }

        if xor == 0 {
            // Case 0: identical — write 00 + previousIndex
            out.writeInt(previousIndex, bits: flagZeroSize)
            size += flagZeroSize
            storedLeadingZeros = 65
        } else {
            let leadingZeros = Int(xor.leadingZeroBitCount)
            let roundedLeading = Self.leadingRound[leadingZeros]

            if trailingZeros > threshold {
                // Case 1: trailing zeros — combined header
                let significantBits = 64 - roundedLeading - trailingZeros
                let header = 512 * (previousValues + previousIndex)
                    + 64 * Self.leadingRepresentation[leadingZeros]
                    + significantBits
                out.writeInt(header, bits: flagOneSize)
                out.writeInt(Int(bitPattern: UInt(xor >> trailingZeros)), bits: significantBits)
                size += flagOneSize + significantBits
                storedLeadingZeros = 65
            } else if roundedLeading == storedLeadingZeros {
                // Case 2: same leading zeros — write 10
                out.writeInt(2, bits: 2)
                let significantBits = 64 - roundedLeading
                writeXor(xor, bits: significantBits)
                size += 2 + significantBits
            } else {
                // Case 3: new leading zeros — write 11 + 3-bit rep
                storedLeadingZeros = roundedLeading
                let significantBits = 64 - roundedLeading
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

    private mutating func writeXor(_ value: UInt64, bits: Int) {
        if bits <= 32 {
            out.writeInt(Int(bitPattern: UInt(value)), bits: bits)
        } else {
            out.writeInt(Int(value >> 32), bits: bits - 32)
            out.writeInt(Int(value & 0xFFFFFFFF), bits: 32)
        }
    }

    public func getOutput() -> [UInt8] {
        return out.buffer
    }

    public mutating func toData() -> Data {
        return out.toData()
    }
}
