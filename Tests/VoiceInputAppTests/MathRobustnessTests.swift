import XCTest
@testable import VoiceInputApp

/// Spoken-formula robustness cases (maintenance record 2026-12-09): the owner's recorded sentences,
/// base forms of operator words, a bare "bracket", q with an index, and unknown words as operands.
/// - must-change: the whole pipeline gives the expected text in both formats.
/// - must-keep: math on and math off give the same text, and the math stage leaves the input alone.
/// - same-as: the input gives the same text as its reference wording.
final class MathRobustnessTests: XCTestCase {
    struct Row: Decodable {
        let id: String
        let kind: String
        let category: String
        let input: String
        let reference: String?
        let scope: String?
        let knownTerms: [String]?
        let idempotent: Bool?
        let expectedUnicode: String?
        let expectedLatex: String?

        private enum CodingKeys: String, CodingKey {
            case id, kind, category, input, reference, scope, knownTerms, idempotent
            case expectedUnicode = "expected_unicode"
            case expectedLatex = "expected_latex"
        }

        var terms: [String] { knownTerms ?? [] }

        func expected(_ format: MathNotationOutputFormat) -> String? {
            format == .latex ? expectedLatex : expectedUnicode
        }
    }

    private static let formats: [MathNotationOutputFormat] = [.unicode, .latex]

    private func rows() throws -> [Row] {
        try MathCorpusSupport.loadJSONL(
            MathCorpusSupport.fixturesDirectory().appendingPathComponent("math-robustness-cases.jsonl"), as: Row.self)
    }

    private func process(_ text: String, _ format: MathNotationOutputFormat, terms: [String] = [], math: Bool = true) -> String {
        TranscriptPostProcessor.process(text, options: MathCorpusSupport.options(format, knownTerms: terms, math: math))
    }

    func testFixtureShape() throws {
        let rows = try rows()
        XCTAssertEqual(Set(rows.map(\.id)).count, rows.count)
        XCTAssertEqual(rows.filter { $0.kind == "must-change" }.count, 72)
        XCTAssertEqual(rows.filter { $0.kind == "must-keep" }.count, 134)
        XCTAssertEqual(rows.filter { $0.kind == "same-as" }.count, 26)
    }

    func testEveryRowBehavesAsItsKindSays() throws {
        var failures: [String] = []
        var passed: [String: Int] = [:]
        for row in try rows() {
            var good = true
            for format in Self.formats {
                let actual = process(row.input, format, terms: row.terms)
                switch row.kind {
                case "must-change":
                    let expected = try XCTUnwrap(row.expected(format), row.id)
                    if actual != expected {
                        good = false
                        failures.append("\(row.id) [\(format)] \(row.input)\n   expected: \(expected)\n   actual:   \(actual)")
                    }
                    if row.scope != "pipeline" {
                        let engine = MathStage.run(row.input, outputFormat: format, knownTerms: row.terms).text
                        if engine != expected {
                            good = false
                            failures.append("\(row.id) [\(format), engine] \(row.input)\n   expected: \(expected)\n   actual:   \(engine)")
                        }
                    }
                case "must-keep":
                    let off = process(row.input, format, terms: row.terms, math: false)
                    let engine = MathStage.run(row.input, outputFormat: format, knownTerms: row.terms).text
                    if actual != off || engine != row.input {
                        good = false
                        failures.append("\(row.id) [\(format)] \(row.input)\n   math off: \(off)\n   math on:  \(actual)\n   engine:   \(engine)")
                    }
                case "same-as":
                    let reference = try XCTUnwrap(row.reference, row.id)
                    let expected = process(reference, format)
                    if actual != expected || expected == process(reference, format, math: false) {
                        good = false
                        failures.append("\(row.id) [\(format)] \(row.input)\n   reference: \(expected)\n   actual:    \(actual)")
                    }
                default:
                    XCTFail("\(row.id): unknown kind \(row.kind)")
                }
            }
            if good { passed[row.kind, default: 0] += 1 }
        }
        print("MathRobustnessTests:", passed.sorted { $0.key < $1.key })
        if !failures.isEmpty { print(failures.joined(separator: "\n")) }
        XCTAssertTrue(failures.isEmpty, "\(failures.count) robustness expectations failed")
    }

    /// Every corpus formula reads the same when its operator words are spoken in the base form
    /// (equals -> equal, times -> time, divided by -> divide by, multiplied by -> multiply by).
    func testCorpusFormulasReadTheSameInBaseForm() throws {
        let replacements = [(" equals ", " equal "), (" times ", " time "), (" divided by ", " divide by "),
                            (" multiplied by ", " multiply by ")]
        var checked = 0
        for row in try MathCorpusSupport.corpus() where row.isMustChange {
            var spoken = " " + row.input + " "
            for (inflected, base) in replacements { spoken = spoken.replacingOccurrences(of: inflected, with: base) }
            spoken = String(spoken.dropFirst().dropLast())
            guard spoken != row.input else { continue }
            checked += 1
            for format in Self.formats {
                XCTAssertEqual(process(spoken, format, terms: row.terms), row.expected(format), "\(row.id) [\(format)] \(spoken)")
            }
        }
        XCTAssertGreaterThan(checked, 100)
    }

    /// I2: processing the output again changes nothing.
    func testIdempotent() throws {
        for row in try rows() where row.idempotent != false {
            for format in Self.formats {
                let once = process(row.input, format, terms: row.terms)
                XCTAssertEqual(process(once, format, terms: row.terms), once, "\(row.id) [\(format)]")
                let stage = MathStage.run(row.input, outputFormat: format, knownTerms: row.terms).text
                XCTAssertEqual(MathStage.run(stage, outputFormat: format, knownTerms: row.terms).text, stage,
                               "\(row.id) [\(format), engine]")
            }
        }
    }
}
