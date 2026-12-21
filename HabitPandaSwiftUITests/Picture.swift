import SwiftUI
import Testing
import UIKit

/// The colors of what a view draws at the default text size in light mode, in the screen's pixels.
struct Picture {
    /// Pixels a point.
    let scale: Int
    let width: Int
    let height: Int
    private let bytes: [UInt8]

    /// `height` is for a view that takes all the height it's given, such as a screen. Without it, the view is as tall
    /// as it needs to be.
    init(of view: some View, width: CGFloat, height: CGFloat? = nil) throws {
        let host = UIHostingController(
            rootView: view.frame(width: width, height: height).environment(\.dynamicTypeSize, .large))
        let size =
            height.map { CGSize(width: width, height: $0) }
            ?? host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = .light
        // Down the screen, clear of the status bar, which blurs what scrolls under it.
        let root = UIViewController()
        root.addChild(host)
        root.view.addSubview(host.view)
        host.view.frame = CGRect(origin: CGPoint(x: 0, y: 300), size: size)
        host.didMove(toParent: root)
        window.rootViewController = root
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()

        let format = UIGraphicsImageRendererFormat()
        scale = Int(scene.traitCollection.displayScale)
        format.scale = CGFloat(scale)
        let image = UIGraphicsImageRenderer(bounds: host.view.bounds, format: format).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
        let picture = try #require(image.cgImage)
        self.width = picture.width
        self.height = picture.height
        var bytes = [UInt8](repeating: 0, count: picture.width * picture.height * 4)
        let bitmap = try #require(
            CGContext(
                data: &bytes, width: picture.width, height: picture.height, bitsPerComponent: 8,
                bytesPerRow: picture.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        bitmap.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        self.bytes = bytes
    }

    /// Whether the pixel is the color, within what drawing it rounds off.
    func shows(_ color: ColorResource, x: Int, y: Int) -> Bool {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        UIColor(resource: color).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
            .getRed(&red, green: &green, blue: &blue, alpha: nil)
        let pixel = bytes[((y * width + x) * 4)...].prefix(3)
        return zip(pixel, [red, green, blue]).allSatisfy { abs(CGFloat($0) - $1 * 255) <= 2 }
    }
}
