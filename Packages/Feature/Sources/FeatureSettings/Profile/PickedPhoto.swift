import Domain
import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

/// 저장 전에 기기에 들고 있는 고른 사진 (FR-AUTH-07 AC6, D-146). `data`는 올릴 바이트(원본 또는 25MP 안으로 줄인 JPEG, D-153),
/// `preview`는 아바타에 그릴 작은 그림이다. 바이트를 비교하지 않고 고를 때마다 새 `id`로 비교한다
public struct PickedPhoto: Equatable, Sendable {
    public let id: UUID
    public let data: Data
    public let mimeType: String
    public let preview: UIImage?

    public init(id: UUID = UUID(), data: Data, mimeType: String, preview: UIImage?) {
        self.id = id
        self.data = data
        self.mimeType = mimeType
        self.preview = preview
    }

    public static func == (lhs: PickedPhoto, rhs: PickedPhoto) -> Bool {
        lhs.id == rhs.id
    }
}

/// 고른 사진을 검사·준비한 결과
public enum PhotoPrepareResult: Equatable, Sendable {
    case ready(PickedPhoto)
    /// 고를 때 검사에서 걸렸다 (D-147): "10MB 이하…" 또는 "JPEG나 PNG…"
    case tooLarge
    case badType
    /// 읽지 못했다 (사진이 사라짐, 메모리 부족 등). 공통 오류로 보인다
    case failed
}

/// 사진 선택기·카메라가 건넨 바이트를 검사하고(10MB·형식, `ProfileRules.check`) 25MP를 넘으면 줄인다(D-153).
/// Store가 UIKit 없이 테스트되게 프로토콜로 나눴다
public protocol PhotoPreparing: Sendable {
    func prepare(_ data: Data) async -> PhotoPrepareResult
}

public struct LivePhotoPreparer: PhotoPreparing {
    /// 아바타 112pt의 3배
    static let previewPixels = 336
    /// 줄여서 다시 쓸 때의 JPEG 품질. 10MB 안에 들 때까지 낮춘다
    static let jpegQualities: [CGFloat] = [0.9, 0.8, 0.7, 0.6]

    public init() {}

    public func prepare(_ data: Data) async -> PhotoPrepareResult {
        await Task.detached(priority: .userInitiated) { Self.prepareNow(data) }.value
    }

    static func prepareNow(_ data: Data) -> PhotoPrepareResult {
        let mimeType: String
        switch ProfileRules.check(data) {
        case .tooLarge: return .tooLarge
        case .badType: return .badType
        case .ok(let type): mimeType = type
        }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else {
            // 앞 바이트는 맞지만 디코드할 수 없다: 서버도 415로 거부한다 (API.md 8.1)
            return .badType
        }
        var upload = data
        var uploadType = mimeType
        if let fitted = ProfileRules.fittedSize(width: width, height: height) {
            guard let jpeg = downscaled(source, maxPixel: max(fitted.width, fitted.height)) else { return .failed }
            upload = jpeg
            uploadType = "image/jpeg"
        }
        let preview = thumbnail(upload, maxPixel: previewPixels).map { UIImage(cgImage: $0) }
        return .ready(PickedPhoto(data: upload, mimeType: uploadType, preview: preview))
    }

    /// 회전을 픽셀에 적용하고 긴 변을 `maxPixel`로 줄인 JPEG
    private static func downscaled(_ source: CGImageSource, maxPixel: Int) -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        // 회전 적용 뒤 한 변이 1px 늘 수 있어 다시 확인한다
        let scaled: CGImage
        if image.width * image.height > ProfileRules.maxPixels, let fitted = ProfileRules.fittedSize(width: image.width, height: image.height) {
            guard let again = resize(image, width: fitted.width, height: fitted.height) else { return nil }
            scaled = again
        } else {
            scaled = image
        }
        for quality in jpegQualities {
            if let jpeg = encodeJPEG(scaled, quality: quality), jpeg.count <= ProfileRules.maxBytes {
                return jpeg
            }
        }
        return nil
    }

    private static func resize(_ image: CGImage, width: Int, height: Int) -> CGImage? {
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    private static func encodeJPEG(_ image: CGImage, quality: CGFloat) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    private static func thumbnail(_ data: Data, maxPixel: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// 카메라가 건넨 그림을 JPEG로 (10MB 안에 들 때까지 품질을 낮춘다). 그다음은 앨범 사진과 같은 `prepare`를 탄다
    public static func cameraJPEG(_ image: UIImage) -> Data? {
        for quality in jpegQualities {
            if let jpeg = image.jpegData(compressionQuality: quality), jpeg.count <= ProfileRules.maxBytes {
                return jpeg
            }
        }
        return image.jpegData(compressionQuality: jpegQualities.last ?? 0.6)
    }
}
