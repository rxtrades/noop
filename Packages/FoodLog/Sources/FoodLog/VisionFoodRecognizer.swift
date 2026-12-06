#if canImport(Vision) && canImport(ImageIO)
import Foundation
import ImageIO
import Vision

/// On-device recognizer built on Apple Vision. No network, no API key.
///
/// 1. Objectness saliency finds up to `maxRegions` distinct things on the plate.
/// 2. `VNClassifyImageRequest` (Apple's built-in image taxonomy, which includes many foods) labels each
///    region crop, so every label carries a location for its pin.
/// 3. The whole photo is classified too, catching foods the saliency pass merged together.
/// `MealDraftBuilder` then maps labels to the bundled table and drops anything it can't place.
public struct VisionFoodRecognizer: FoodRecognizer {
    public var maxRegions: Int
    public var labelsPerRegion: Int
    public var minConfidence: Float

    public init(maxRegions: Int = 4, labelsPerRegion: Int = 40, minConfidence: Float = 0.01) {
        self.maxRegions = maxRegions; self.labelsPerRegion = labelsPerRegion; self.minConfidence = minConfidence
    }

    public enum RecognizerError: Error { case undecodableImage }

    public func recognize(imageData: Data) async throws -> [RecognizedFood] {
        let config = self
        return try await Task.detached(priority: .userInitiated) {
            try config.recognizeSync(imageData)
        }.value
    }

    func recognizeSync(_ data: Data) throws -> [RecognizedFood] {
        guard let image = Self.decode(data, maxPixel: 1024) else { throw RecognizerError.undecodableImage }
        var out: [RecognizedFood] = []

        // Regions first (each label gets a pin location).
        let saliency = VNGenerateObjectnessBasedSaliencyImageRequest()
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([saliency])
        let objects: [VNRectangleObservation] = saliency.results?.first?.salientObjects ?? []
        var rects: [CGRect] = objects.map { $0.boundingBox }
        rects = rects.filter { r in
            let area: CGFloat = r.width * r.height
            return area > 0.02 && area < 0.85
        }
        rects.sort { a, b in (a.width * a.height) > (b.width * b.height) }
        var boxes: [CGRect] = Array(rects.prefix(maxRegions))
        // A plate usually comes back as ONE salient object. Tile it (2×2 overlapping quadrants plus the
        // centre) so each food on it gets its own crop and therefore its own pin location.
        let plate: CGRect = boxes.first.map { $0.width * $0.height > 0.35 ? $0 : CGRect(x: 0, y: 0, width: 1, height: 1) }
            ?? CGRect(x: 0, y: 0, width: 1, height: 1)
        if boxes.count <= 1 {
            boxes = Self.tiles(in: plate)
        }

        for box in boxes {
            let iw = CGFloat(image.width), ih = CGFloat(image.height)
            let px = CGRect(x: box.minX * iw, y: (1 - box.maxY) * ih, width: box.width * iw, height: box.height * ih)
            guard let crop = image.cropping(to: px.integral) else { continue }
            let region = NormalizedRect(x: Double(box.minX), y: Double(1 - box.maxY),
                                        width: Double(box.width), height: Double(box.height))
            out += try classify(crop).map { RecognizedFood(label: $0.0, confidence: $0.1, region: region) }
        }
        // Whole photo (no location).
        out += try classify(image).map { RecognizedFood(label: $0.0, confidence: $0.1, region: nil) }
        return out
    }

    private func classify(_ image: CGImage) throws -> [(String, Double)] {
        let request = VNClassifyImageRequest()
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        return (request.results ?? [])
            .filter { $0.confidence >= minConfidence }
            .prefix(labelsPerRegion)
            .map { ($0.identifier, Double($0.confidence)) }
    }

    /// Five overlapping crops covering a box (Vision coordinates, origin bottom-left).
    static func tiles(in r: CGRect) -> [CGRect] {
        let w: CGFloat = r.width * 0.6, h: CGFloat = r.height * 0.6
        let xs: [CGFloat] = [r.minX, r.maxX - w], ys: [CGFloat] = [r.minY, r.maxY - h]
        var out: [CGRect] = []
        for y in ys { for x in xs { out.append(CGRect(x: x, y: y, width: w, height: h)) } }
        out.append(CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h))
        return out
    }

    /// Decode with EXIF orientation applied, downscaled so the long side is ≤ maxPixel.
    static func decode(_ data: Data, maxPixel: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }
}
#endif
