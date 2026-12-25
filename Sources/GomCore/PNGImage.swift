import Foundation
import ImageIO
import UniformTypeIdentifiers

struct PNGImage {
    let data: Data
    let width: Int
    let height: Int

    init?(_ image: Data) {
        guard
            let source = CGImageSourceCreateWithData(image as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        let orientation = properties[kCGImagePropertyOrientation] as? Int ?? 1
        let isTurned = (5...8).contains(orientation)
        self.width = isTurned ? height : width
        self.height = isTurned ? width : height

        let png = UTType.png.identifier as CFString
        if CGImageSourceGetType(source) == png {
            data = image
            return
        }
        let converted = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(converted, png, 1, nil) else { return nil }
        CGImageDestinationAddImageFromSource(destination, source, 0, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        data = converted as Data
    }
}
