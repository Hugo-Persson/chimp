import Testing
import Foundation
@testable import Chimp

// MARK: - chimpEncode UInt16 tests

@Suite("chimpEncode UInt16")
struct ChimpEncodeUInt16Tests {

    @Test("empty array")
    func emptyArray() {
        let values: [UInt16] = []
        let data = chimpEncode(values)
        #expect(data.count == 4)
        #expect(data == Data([0, 0, 0, 0]))
    }

    @Test("single value roundtrip")
    func singleValue() {
        let values: [UInt16] = [42]
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeUInt16(encoded)
        #expect(decoded == values)
    }

    @Test("two identical values roundtrip")
    func twoIdentical() {
        let values: [UInt16] = [1000, 1000]
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeUInt16(encoded)
        #expect(decoded == values)
    }

    @Test("monotonically increasing roundtrip")
    func increasing() {
        let values: [UInt16] = (0..<100).map { UInt16($0) }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeUInt16(encoded)
        #expect(decoded == values)
    }

    @Test("all zeros roundtrip")
    func allZeros() {
        let values = [UInt16](repeating: 0, count: 50)
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeUInt16(encoded)
        #expect(decoded == values)
    }

    @Test("max values roundtrip")
    func maxValues() {
        let values = [UInt16](repeating: UInt16.max, count: 50)
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeUInt16(encoded)
        #expect(decoded == values)
    }

    @Test("alternating values roundtrip")
    func alternating() {
        let values: [UInt16] = (0..<100).map { $0 % 2 == 0 ? 100 : 65000 }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeUInt16(encoded)
        #expect(decoded == values)
    }

    @Test("large block roundtrip")
    func largeBlock() {
        let values: [UInt16] = (0..<1000).map { UInt16($0 % 256) }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeUInt16(encoded)
        #expect(decoded == values)
    }

    @Test("random values roundtrip")
    func randomValues() {
        var rng = SeededRNG(seed: 12345)
        let values: [UInt16] = (0..<500).map { _ in UInt16.random(in: 0...UInt16.max, using: &rng) }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeUInt16(encoded)
        #expect(decoded == values)
    }

    @Test("slowly changing values roundtrip")
    func slowlyChanging() {
        var values: [UInt16] = []
        var current: UInt16 = 30000
        for _ in 0..<200 {
            values.append(current)
            let delta = Int16.random(in: -5...5)
            current = UInt16(clamping: Int(current) + Int(delta))
        }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeUInt16(encoded)
        #expect(decoded == values)
    }

    @Test("compresses identical values well")
    func compression() {
        let values = [UInt16](repeating: 42, count: 100)
        let encoded = chimpEncode(values)
        let rawSize = values.count * 2
        #expect(encoded.count < rawSize / 2)
    }
}

// MARK: - chimpEncode128 UInt16 tests

@Suite("chimpEncode128 UInt16")
struct ChimpEncode128UInt16Tests {

    @Test("empty array")
    func emptyArray() {
        let values: [UInt16] = []
        let data = chimpEncode128(values)
        #expect(data.count == 4)
        #expect(data == Data([0, 0, 0, 0]))
    }

    @Test("single value roundtrip")
    func singleValue() {
        let values: [UInt16] = [42]
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128UInt16(encoded)
        #expect(decoded == values)
    }

    @Test("two identical values roundtrip")
    func twoIdentical() {
        let values: [UInt16] = [1000, 1000]
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128UInt16(encoded)
        #expect(decoded == values)
    }

    @Test("monotonically increasing roundtrip")
    func increasing() {
        let values: [UInt16] = (0..<100).map { UInt16($0) }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128UInt16(encoded)
        #expect(decoded == values)
    }

    @Test("all zeros roundtrip")
    func allZeros() {
        let values = [UInt16](repeating: 0, count: 50)
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128UInt16(encoded)
        #expect(decoded == values)
    }

    @Test("max values roundtrip")
    func maxValues() {
        let values = [UInt16](repeating: UInt16.max, count: 50)
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128UInt16(encoded)
        #expect(decoded == values)
    }

    @Test("alternating values roundtrip")
    func alternating() {
        let values: [UInt16] = (0..<100).map { $0 % 2 == 0 ? 100 : 65000 }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128UInt16(encoded)
        #expect(decoded == values)
    }

    @Test("large block roundtrip")
    func largeBlock() {
        let values: [UInt16] = (0..<1000).map { UInt16($0 % 256) }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128UInt16(encoded)
        #expect(decoded == values)
    }

    @Test("random values roundtrip")
    func randomValues() {
        var rng = SeededRNG(seed: 12345)
        let values: [UInt16] = (0..<500).map { _ in UInt16.random(in: 0...UInt16.max, using: &rng) }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128UInt16(encoded)
        #expect(decoded == values)
    }

    @Test("repeating pattern beyond window roundtrip")
    func repeatingPattern() {
        let pattern: [UInt16] = [100, 200, 300, 400, 500, 600, 700, 800, 900, 1000]
        var values: [UInt16] = []
        for _ in 0..<30 {
            values.append(contentsOf: pattern)
        }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128UInt16(encoded)
        #expect(decoded == values)
    }

    @Test("more than 128 unique values roundtrip")
    func manyUniqueValues() {
        let values: [UInt16] = (0..<200).map { UInt16($0 * 100) }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128UInt16(encoded)
        #expect(decoded == values)
    }

    @Test("compresses identical values well")
    func compression() {
        let values = [UInt16](repeating: 42, count: 100)
        let encoded = chimpEncode128(values)
        let rawSize = values.count * 2
        #expect(encoded.count < rawSize)
    }
}

// MARK: - chimpEncode Float tests

@Suite("chimpEncode Float")
struct ChimpEncodeFloatTests {

    @Test("empty array")
    func emptyArray() {
        let values: [Float] = []
        let data = chimpEncode(values)
        #expect(data.count == 4)
        #expect(data == Data([0, 0, 0, 0]))
    }

    @Test("single value roundtrip")
    func singleValue() {
        let values: [Float] = [3.14]
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeFloat(encoded)
        #expect(decoded == values)
    }

    @Test("two identical values roundtrip")
    func twoIdentical() {
        let values: [Float] = [1.5, 1.5]
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeFloat(encoded)
        #expect(decoded == values)
    }

    @Test("integer-like floats roundtrip")
    func integerLike() {
        let values: [Float] = (0..<100).map { Float($0) }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeFloat(encoded)
        #expect(decoded == values)
    }

    @Test("all zeros roundtrip")
    func allZeros() {
        let values = [Float](repeating: 0.0, count: 50)
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeFloat(encoded)
        #expect(decoded == values)
    }

    @Test("negative values roundtrip")
    func negativeValues() {
        let values: [Float] = [-1.0, -2.5, -100.3, -0.001, 0.0, 0.001, 100.3, 2.5, 1.0]
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeFloat(encoded)
        #expect(decoded == values)
    }

    @Test("special float values roundtrip")
    func specialValues() {
        let values: [Float] = [0.0, -0.0, Float.infinity, -Float.infinity, Float.leastNonzeroMagnitude]
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeFloat(encoded)
        // Compare bit patterns since -0.0 == 0.0 but has different bits
        let originalBits = values.map { $0.bitPattern }
        let decodedBits = decoded.map { $0.bitPattern }
        #expect(originalBits == decodedBits)
    }

    @Test("slowly changing temperature-like data roundtrip")
    func temperatureData() {
        var values: [Float] = []
        var temp: Float = 20.0
        for _ in 0..<200 {
            values.append(temp)
            temp += Float.random(in: -0.5...0.5)
        }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeFloat(encoded)
        #expect(decoded == values)
    }

    @Test("large block roundtrip")
    func largeBlock() {
        let values: [Float] = (0..<1000).map { Float($0) * 0.1 }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeFloat(encoded)
        #expect(decoded == values)
    }

    @Test("random values roundtrip")
    func randomValues() {
        var rng = SeededRNG(seed: 67890)
        let values: [Float] = (0..<500).map { _ in
            Float(bitPattern: UInt32.random(in: 0...UInt32.max, using: &rng))
        }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeFloat(encoded)
        let originalBits = values.map { $0.bitPattern }
        let decodedBits = decoded.map { $0.bitPattern }
        #expect(originalBits == decodedBits)
    }

    @Test("compresses identical values well")
    func compression() {
        let values = [Float](repeating: 42.0, count: 100)
        let encoded = chimpEncode(values)
        let rawSize = values.count * 4
        #expect(encoded.count < rawSize / 2)
    }
}

// MARK: - chimpEncode128 Float tests

@Suite("chimpEncode128 Float")
struct ChimpEncode128FloatTests {

    @Test("empty array")
    func emptyArray() {
        let values: [Float] = []
        let data = chimpEncode128(values)
        #expect(data.count == 4)
        #expect(data == Data([0, 0, 0, 0]))
    }

    @Test("single value roundtrip")
    func singleValue() {
        let values: [Float] = [3.14]
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Float(encoded)
        #expect(decoded == values)
    }

    @Test("two identical values roundtrip")
    func twoIdentical() {
        let values: [Float] = [1.5, 1.5]
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Float(encoded)
        #expect(decoded == values)
    }

    @Test("integer-like floats roundtrip")
    func integerLike() {
        let values: [Float] = (0..<100).map { Float($0) }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Float(encoded)
        #expect(decoded == values)
    }

    @Test("negative values roundtrip")
    func negativeValues() {
        let values: [Float] = [-1.0, -2.5, -100.3, -0.001, 0.0, 0.001, 100.3, 2.5, 1.0]
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Float(encoded)
        #expect(decoded == values)
    }

    @Test("repeating pattern beyond window roundtrip")
    func repeatingPattern() {
        let pattern: [Float] = [1.1, 2.2, 3.3, 4.4, 5.5, 6.6, 7.7, 8.8, 9.9, 10.0]
        var values: [Float] = []
        for _ in 0..<30 {
            values.append(contentsOf: pattern)
        }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Float(encoded)
        #expect(decoded == values)
    }

    @Test("large block roundtrip")
    func largeBlock() {
        let values: [Float] = (0..<1000).map { Float($0) * 0.1 }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Float(encoded)
        #expect(decoded == values)
    }

    @Test("random values roundtrip")
    func randomValues() {
        var rng = SeededRNG(seed: 67890)
        let values: [Float] = (0..<500).map { _ in
            Float(bitPattern: UInt32.random(in: 0...UInt32.max, using: &rng))
        }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Float(encoded)
        let originalBits = values.map { $0.bitPattern }
        let decodedBits = decoded.map { $0.bitPattern }
        #expect(originalBits == decodedBits)
    }

    @Test("compresses identical values well")
    func compression() {
        let values = [Float](repeating: 42.0, count: 100)
        let encoded = chimpEncode128(values)
        let rawSize = values.count * 4
        #expect(encoded.count < rawSize)
    }
}

// MARK: - chimpEncode Double tests

@Suite("chimpEncode Double")
struct ChimpEncodeDoubleTests {

    @Test("empty array")
    func emptyArray() {
        let values: [Double] = []
        let data = chimpEncode(values)
        #expect(data.count == 4)
    }

    @Test("single value roundtrip")
    func singleValue() {
        let values: [Double] = [3.141592653589793]
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeDouble(encoded)
        #expect(decoded == values)
    }

    @Test("two identical values roundtrip")
    func twoIdentical() {
        let values: [Double] = [1.5, 1.5]
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeDouble(encoded)
        #expect(decoded == values)
    }

    @Test("integer-like doubles roundtrip")
    func integerLike() {
        let values: [Double] = (0..<100).map { Double($0) }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeDouble(encoded)
        #expect(decoded == values)
    }

    @Test("negative values roundtrip")
    func negativeValues() {
        let values: [Double] = [-1.0, -2.5, -100.3, -0.001, 0.0, 0.001, 100.3, 2.5, 1.0]
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeDouble(encoded)
        #expect(decoded == values)
    }

    @Test("special double values roundtrip")
    func specialValues() {
        let values: [Double] = [0.0, -0.0, Double.infinity, -Double.infinity, Double.leastNonzeroMagnitude]
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeDouble(encoded)
        let originalBits = values.map { $0.bitPattern }
        let decodedBits = decoded.map { $0.bitPattern }
        #expect(originalBits == decodedBits)
    }

    @Test("large block roundtrip")
    func largeBlock() {
        let values: [Double] = (0..<1000).map { Double($0) * 0.1 }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeDouble(encoded)
        #expect(decoded == values)
    }

    @Test("random values roundtrip")
    func randomValues() {
        var rng = SeededRNG(seed: 99999)
        let values: [Double] = (0..<500).map { _ in
            Double(bitPattern: UInt64.random(in: 0...UInt64.max, using: &rng))
        }
        let encoded = chimpEncode(values)
        let decoded = chimpDecodeDouble(encoded)
        let originalBits = values.map { $0.bitPattern }
        let decodedBits = decoded.map { $0.bitPattern }
        #expect(originalBits == decodedBits)
    }

    @Test("compresses identical values well")
    func compression() {
        let values = [Double](repeating: 42.0, count: 100)
        let encoded = chimpEncode(values)
        let rawSize = values.count * 8
        #expect(encoded.count < rawSize / 2)
    }
}

// MARK: - chimpEncode128 Double tests

@Suite("chimpEncode128 Double")
struct ChimpEncode128DoubleTests {

    @Test("empty array")
    func emptyArray() {
        let values: [Double] = []
        let data = chimpEncode128(values)
        #expect(data.count == 4)
    }

    @Test("single value roundtrip")
    func singleValue() {
        let values: [Double] = [3.141592653589793]
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Double(encoded)
        #expect(decoded == values)
    }

    @Test("integer-like doubles roundtrip")
    func integerLike() {
        let values: [Double] = (0..<100).map { Double($0) }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Double(encoded)
        #expect(decoded == values)
    }

    @Test("repeating pattern roundtrip")
    func repeatingPattern() {
        let pattern: [Double] = [1.1, 2.2, 3.3, 4.4, 5.5, 6.6, 7.7, 8.8, 9.9, 10.0]
        var values: [Double] = []
        for _ in 0..<30 { values.append(contentsOf: pattern) }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Double(encoded)
        #expect(decoded == values)
    }

    @Test("large block roundtrip")
    func largeBlock() {
        let values: [Double] = (0..<1000).map { Double($0) * 0.1 }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Double(encoded)
        #expect(decoded == values)
    }

    @Test("random values roundtrip")
    func randomValues() {
        var rng = SeededRNG(seed: 99999)
        let values: [Double] = (0..<500).map { _ in
            Double(bitPattern: UInt64.random(in: 0...UInt64.max, using: &rng))
        }
        let encoded = chimpEncode128(values)
        let decoded = chimpDecode128Double(encoded)
        let originalBits = values.map { $0.bitPattern }
        let decodedBits = decoded.map { $0.bitPattern }
        #expect(originalBits == decodedBits)
    }

    @Test("compresses identical values well")
    func compression() {
        let values = [Double](repeating: 42.0, count: 100)
        let encoded = chimpEncode128(values)
        let rawSize = values.count * 8
        #expect(encoded.count < rawSize)
    }
}

// MARK: - Test helpers

func readHeader(_ data: Data) -> Int {
    guard data.count >= 4 else { return 0 }
    return Int(data[0]) << 24 | Int(data[1]) << 16 | Int(data[2]) << 8 | Int(data[3])
}

func chimpDecodeUInt16(_ data: Data) -> [UInt16] {
    let count = readHeader(data)
    guard count > 0 else { return [] }
    let payload = data.subdata(in: 4..<data.count)
    var decompressor = Chimp16Decompressor(payload)
    var result: [UInt16] = []
    for _ in 0..<count {
        guard let value = decompressor.readValue() else { break }
        result.append(value)
    }
    return result
}

func chimpDecode128UInt16(_ data: Data) -> [UInt16] {
    let count = readHeader(data)
    guard count > 0 else { return [] }
    let payload = data.subdata(in: 4..<data.count)
    var decompressor = ChimpN16Decompressor(payload, previousValues: 128)
    var result: [UInt16] = []
    for _ in 0..<count {
        guard let value = decompressor.readValue() else { break }
        result.append(value)
    }
    return result
}

func chimpDecodeFloat(_ data: Data) -> [Float] {
    let count = readHeader(data)
    guard count > 0 else { return [] }
    let payload = data.subdata(in: 4..<data.count)
    var decompressor = Chimp32Decompressor(payload)
    var result: [Float] = []
    for _ in 0..<count {
        guard let bits = decompressor.readValue() else { break }
        result.append(Float(bitPattern: bits))
    }
    return result
}

func chimpDecode128Float(_ data: Data) -> [Float] {
    let count = readHeader(data)
    guard count > 0 else { return [] }
    let payload = data.subdata(in: 4..<data.count)
    var decompressor = ChimpN32Decompressor(payload, previousValues: 128)
    var result: [Float] = []
    for _ in 0..<count {
        guard let bits = decompressor.readValue() else { break }
        result.append(Float(bitPattern: bits))
    }
    return result
}

func chimpDecodeDouble(_ data: Data) -> [Double] {
    let count = readHeader(data)
    guard count > 0 else { return [] }
    let payload = data.subdata(in: 4..<data.count)
    var decompressor = Chimp64Decompressor(payload)
    var result: [Double] = []
    for _ in 0..<count {
        guard let bits = decompressor.readValue() else { break }
        result.append(Double(bitPattern: bits))
    }
    return result
}

func chimpDecode128Double(_ data: Data) -> [Double] {
    let count = readHeader(data)
    guard count > 0 else { return [] }
    let payload = data.subdata(in: 4..<data.count)
    var decompressor = ChimpN64Decompressor(payload, previousValues: 128)
    var result: [Double] = []
    for _ in 0..<count {
        guard let bits = decompressor.readValue() else { break }
        result.append(Double(bitPattern: bits))
    }
    return result
}

/// Deterministic RNG for reproducible tests.
struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}
