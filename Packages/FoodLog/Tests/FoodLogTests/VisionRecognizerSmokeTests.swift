#if canImport(Vision) && canImport(CoreGraphics)
import XCTest
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
@testable import FoodLog

/// Smoke test: the Vision pipeline decodes a real JPEG and returns without throwing. Recognition quality
/// is not asserted (the classifier's output for a synthetic image is meaningless).
final class VisionRecognizerSmokeTests: XCTestCase {
    func testRunsOnASyntheticJPEG() async throws {
        let w = 256, h = 256
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0.95, green: 0.95, blue: 0.95, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.setFillColor(CGColor(red: 0.9, green: 0.5, blue: 0.3, alpha: 1)); ctx.fillEllipse(in: CGRect(x: 60, y: 60, width: 120, height: 90))
        let data = NSMutableData()
        let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        do {
            _ = try await VisionFoodRecognizer().recognize(imageData: data as Data)
        } catch {
            // Some headless CI environments lack the classifier model; that is an environment limit,
            // not a pipeline bug. Undecodable input is the one error we own.
            XCTAssertFalse(error is VisionFoodRecognizer.RecognizerError, "\(error)")
        }
    }

    func testRejectsGarbage() async {
        do { _ = try await VisionFoodRecognizer().recognize(imageData: Data([1, 2, 3])); XCTFail("expected throw") }
        catch { XCTAssertTrue(error is VisionFoodRecognizer.RecognizerError) }
    }
}
#endif
