import Testing

/// The tests' own functions, against values worked out elsewhere.
struct FunctionsTests {
    @Test func theFunctionsHaveTheirValues() {
        #expect(abs(sine(1) - 0.841_470_984_807_896_5) < 1e-14)
        #expect(abs(sine(-10) - 0.544_021_110_889_369_8) < 1e-14)
        #expect(abs(cosine(3) + 0.989_992_496_600_445_4) < 1e-14)
        #expect(abs(exponential(1) - 2.718_281_828_459_045) < 1e-12)
        #expect(abs(logarithm(10) - 2.302_585_092_994_046) < 1e-14)
        #expect(abs(logarithm(0.3) + 1.203_972_804_325_936) < 1e-14)
        #expect(abs(arctangent(1) - .pi / 4) < 1e-12)
        #expect(abs(arctangent(-1e6) + .pi / 2 - 1e-6) < 1e-12)
    }
}
