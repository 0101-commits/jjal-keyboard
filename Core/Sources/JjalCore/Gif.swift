import CoreGraphics
import Foundation
import ImageIO

/// 움짤 파일 다루기. 본체 앱에서만 무거운 일을 하고, 키보드는 만들어 둔 작은 미리보기만 읽는다.
public enum Gif {
    public static let type = "com.compuserve.gif"

    public struct Info: Equatable {
        public let width: Int, height: Int, frames: Int
    }

    /// GIF 가 아니면 nil
    public static func info(_ data: Data) -> Info? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(src) as String? == type,
              let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        return Info(width: w, height: h, frames: CGImageSourceGetCount(src))
    }

    /// 긴 쪽 maxPixel, 장면 maxFrames 개 이하로 줄인 움짤. 전체 재생 시간은 그대로 둔다.
    public static func preview(_ data: Data, maxPixel: Int = 200, maxFrames: Int = 20) -> Data? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let count = CGImageSourceGetCount(src)
        guard count > 0 else { return nil }
        let step = max(1, Int((Double(count) / Double(maxFrames)).rounded(.up)))
        var frames: [(CGImage, Double)] = []
        for start in stride(from: 0, to: count, by: step) {
            let time = (start..<min(start + step, count)).reduce(0) { $0 + delay(src, $1) }
            autoreleasepool {
                if let img = CGImageSourceCreateImageAtIndex(src, start, nil), let small = shrink(img, maxPixel) {
                    frames.append((small, time))
                }
            }
        }
        return encode(frames)
    }

    public static func encode(_ frames: [(CGImage, Double)]) -> Data? {
        let out = NSMutableData()
        guard !frames.isEmpty,
              let dst = CGImageDestinationCreateWithData(out, type as CFString, frames.count, nil) else { return nil }
        CGImageDestinationSetProperties(dst, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for (img, time) in frames {
            CGImageDestinationAddImage(dst, img, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: time]] as CFDictionary)
        }
        return CGImageDestinationFinalize(dst) ? out as Data : nil
    }

    static func delay(_ src: CGImageSource, _ i: Int) -> Double {
        let p = CGImageSourceCopyPropertiesAtIndex(src, i, nil) as? [CFString: Any]
        let g = p?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let d = (g?[kCGImagePropertyGIFUnclampedDelayTime] as? Double) ?? (g?[kCGImagePropertyGIFDelayTime] as? Double) ?? 0.1
        return d < 0.011 ? 0.1 : d
    }

    private static func shrink(_ img: CGImage, _ maxPixel: Int) -> CGImage? {
        let r = min(1, Double(maxPixel) / Double(max(img.width, img.height)))
        let w = max(1, Int(Double(img.width) * r)), h = max(1, Int(Double(img.height) * r))
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()
    }
}
