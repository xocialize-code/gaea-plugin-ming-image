import Foundation
import MLXMingImage
import MLXToolKit
import MingPlugin
import Testing

// back_layer_translucent (LayerPlugin.swift): more than 10% of the back layer below α 0.95, counted only where the
// input is opaque, and not judged when under 5% of the input is opaque (AB-A-0375).

/// A PNG whose alpha is `alpha(x, y)`, mid-grey colour.
private func png(_ width: Int, _ height: Int, alpha: (Int, Int) -> UInt8) throws -> Image {
    var rgba = [UInt8](repeating: 128, count: width * height * 4)
    for y in 0..<height {
        for x in 0..<width { rgba[(y * width + x) * 4 + 3] = alpha(x, y) }
    }
    return try MingImageIO.pngImage(rgba: rgba, width: width, height: height)
}

private func opaque(_: Int, _: Int) -> UInt8 { 255 }

/// Opaque in the left `share` of the width, clear in the rest: a cut-out.
private func cutOut(_ share: Double, width: Int) -> (Int, Int) -> UInt8 {
    { x, _ in Double(x) < share * Double(width) ? 255 : 0 }
}

@Suite struct BackLayerTranslucent {
    @Test func opaqueInputWithTranslucentBackLayerWarns() throws {
        let input = try png(64, 64, alpha: opaque)
        let back = try png(64, 64) { _, _ in 180 } // mean α 0.71, as on the jazz poster at seed 7
        #expect(backLayerIsTranslucent(back, input: input))
    }

    @Test func opaqueInputWithOpaqueBackLayerIsSilent() throws {
        let input = try png(64, 64, alpha: opaque)
        #expect(!backLayerIsTranslucent(try png(64, 64, alpha: opaque), input: input))
    }

    @Test func opaqueInputGivesTheWholeLayerVerdict() throws {
        // Translucent in the top rows only, around the 10% line: the verdict with an opaque input matches the
        // whole-layer count (no input) on both sides of it.
        let input = try png(100, 100, alpha: opaque)
        for rows in [5, 10, 11, 20, 60] {
            let back = try png(100, 100) { _, y in y < rows ? 200 : 255 }
            #expect(backLayerIsTranslucent(back, input: input) == backLayerIsTranslucent(back), "rows \(rows)")
            #expect(backLayerIsTranslucent(back) == (rows > 10), "rows \(rows)")
        }
    }

    @Test func cutOutWithBackLayerFollowingItsAlphaIsSilent() throws {
        // The sticker case: a third opaque, the back layer clear wherever the input is (68% of it below α 0.95).
        let alpha = cutOut(1.0 / 3, width: 96)
        let input = try png(96, 96, alpha: alpha)
        let back = try png(96, 96, alpha: alpha)
        #expect(!backLayerIsTranslucent(back, input: input))
        #expect(backLayerIsTranslucent(back), "the whole-layer count, plugin 0.5.0's, warned")
    }

    @Test func cutOutWithBackLayerTranslucentUnderTheSubjectWarns() throws {
        let input = try png(96, 96, alpha: cutOut(1.0 / 3, width: 96))
        let back = try png(96, 96) { _, _ in 0 }
        #expect(backLayerIsTranslucent(back, input: input))
    }

    @Test func mostlyClearInputIsNotJudged() throws {
        // 3% opaque: under the 5% floor, so no warning however clear the back layer is.
        let input = try png(100, 100, alpha: cutOut(0.03, width: 100))
        let back = try png(100, 100) { _, _ in 0 }
        #expect(!backLayerIsTranslucent(back, input: input))
        // 6%: judged.
        #expect(backLayerIsTranslucent(back, input: try png(100, 100, alpha: cutOut(0.06, width: 100))))
    }

    @Test func inputAndLayerAtDifferentSizes() throws {
        // A 1024-style input against a 512-style layer (and a non-square one), the mask sampled to the layer's size.
        let input = try png(128, 128, alpha: cutOut(0.5, width: 128))
        let following = try png(64, 64, alpha: cutOut(0.5, width: 64))
        #expect(!backLayerIsTranslucent(following, input: input))
        let clearUnderSubject = try png(64, 64) { x, _ in x < 32 ? 100 : 0 }
        #expect(backLayerIsTranslucent(clearUnderSubject, input: input))

        let wide = try png(160, 90, alpha: cutOut(0.5, width: 160))
        #expect(!backLayerIsTranslucent(try png(80, 45, alpha: cutOut(0.5, width: 80)), input: wide))
        #expect(backLayerIsTranslucent(try png(80, 45) { _, _ in 0 }, input: wide))
    }

    @Test func unreadableInputIsNotJudged() throws {
        let back = try png(32, 32) { _, _ in 0 }
        #expect(!backLayerIsTranslucent(back, input: Image(format: .png, data: Data([0, 1, 2, 3]))))
    }
}
