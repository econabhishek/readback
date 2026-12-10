import Foundation

// Run from Source with:
// swiftc -parse-as-library Keys.swift PDFMath.swift Engine.swift Stream.swift Tests/PDFMathTests.swift -o /tmp/readback-tests && /tmp/readback-tests
@main struct PDFMathTests {
    static func main() throws {
        // Captured from PDFKit's page selection of a typeset regression and a stacked summation.
        let copy = "We estimate the relationship between donations and clearances.\nYit =αi +βDit +εit. (1)\nThe approval rate rose by 22.8 percent. We also report the return per rupee.\nG\nV =HXsgρg. (2)\ng=1\nThe sample has 112 projects. The coefficient is 0.55."
        let expected = "We estimate the relationship between donations and clearances. The approval rate rose by 22.8 percent. We also report the return per rupee. The sample has 112 projects. The coefficient is 0.55."
        let actual = PDFMath.removingEquations(from:copy).split(whereSeparator:{ $0.isWhitespace }).joined(separator:" ")
        precondition(actual == expected)
        for keep in ["Costs range from $10 to $20.", "Revenue = 100", "p < 0.05", "N = 112.", "As of 11/26/2026", "The estimate is 0.55 percentage points."] {
            precondition(PDFMath.removingEquations(from:keep) == keep,keep)
        }
        for drop in ["E = mc²", "V = H\nG\nX\ng=1\nsgρg. (2)", "yᵢ = α + βxᵢ + εᵢ\n\n(3)"] {
            precondition(PDFMath.removingEquations(from:drop).isEmpty,drop)
        }
        let source = "The effect (see the appendix) is 22.8 percent."
        let result = try PDFMath.joinExcerpts(["The effect","is 22.8 percent."],from:source)
        precondition(result == "The effect is 22.8 percent.")
        do { _ = try PDFMath.joinExcerpts(["The effect equals twenty percent."],from:source); fatalError("Accepted a rewrite") } catch {}
        print("PDF math regression tests passed.")
    }
}
