import SwiftUI
import Testing
import UIKit

/// The colors of what a view draws at the default text size, in the screen's pixels: in light mode, or in the look asked
/// for.
struct Picture {
    /// How the iPhone shows the app: light or dark, and with Increase Contrast or without.
    enum Look: CaseIterable {
        case light, dark, lightIncreased, darkIncreased

        var scheme: ColorScheme { self == .light || self == .lightIncreased ? .light : .dark }
        var increasedContrast: Bool { self == .lightIncreased || self == .darkIncreased }

        fileprivate var style: UIUserInterfaceStyle { scheme == .dark ? .dark : .light }
        fileprivate var contrast: UIAccessibilityContrast { increasedContrast ? .high : .normal }
    }

    /// Pixels a point.
    let scale: Int
    let width: Int
    let height: Int
    private let look: Look
    private let bytes: [UInt8]

    /// `height` is for a view that takes all the height it's given, such as a screen. Without it, the view is as tall
    /// as it needs to be.
    init(of view: some View, width: CGFloat, height: CGFloat? = nil) throws {
        self = try #require(try Self.each(of: view, width: width, height: height, in: [.light]).first)
    }

    /// One view that stays up while the iPhone goes from each look to the next, in each of them.
    static func each(of view: some View, width: CGFloat, height: CGFloat? = nil, in looks: [Look]) throws -> [Picture] {
        let host = UIHostingController(
            rootView: view.frame(width: width, height: height).environment(\.dynamicTypeSize, .large))
        let size =
            height.map { CGSize(width: width, height: $0) }
            ?? host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        // Down the screen, clear of the status bar, which blurs what scrolls under it.
        let root = UIViewController()
        root.addChild(host)
        root.view.addSubview(host.view)
        host.view.frame = CGRect(origin: CGPoint(x: 0, y: 300), size: size)
        host.didMove(toParent: root)
        window.rootViewController = root
        defer { window.isHidden = true }
        return try looks.map { look in
            window.traitOverrides.userInterfaceStyle = look.style
            window.traitOverrides.accessibilityContrast = look.contrast
            window.isHidden = false
            window.layoutIfNeeded()
            return try Picture(of: host.view, in: look, scale: scene.traitCollection.displayScale)
        }
    }

    private init(of view: UIView, in look: Look, scale: CGFloat) throws {
        let format = UIGraphicsImageRendererFormat()
        self.look = look
        self.scale = Int(scale)
        format.scale = scale
        let image = UIGraphicsImageRenderer(bounds: view.bounds, format: format).image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        let picture = try #require(image.cgImage)
        width = picture.width
        height = picture.height
        var bytes = [UInt8](repeating: 0, count: picture.width * picture.height * 4)
        let bitmap = try #require(
            CGContext(
                data: &bytes, width: picture.width, height: picture.height, bitsPerComponent: 8,
                bytesPerRow: picture.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        bitmap.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        self.bytes = bytes
    }

    /// The box around every pixel that isn't the same in another picture of the same size, in points, or nil when they're
    /// the same. With a box to look in, only there.
    func difference(from other: Picture, in box: CGRect = .infinite) -> CGRect? {
        guard width == other.width, height == other.height else { return .infinite }
        let box = box.applying(CGAffineTransform(scaleX: CGFloat(scale), y: CGFloat(scale)))
        var left = width
        var right = -1
        var top = height
        var bottom = -1
        for y in 0..<height {
            for x in 0..<width
            where box.contains(CGPoint(x: x, y: y))
                && bytes[((y * width + x) * 4)...].prefix(3) != other.bytes[((y * width + x) * 4)...].prefix(3)
            {
                left = min(left, x)
                right = max(right, x)
                top = min(top, y)
                bottom = y
            }
        }
        guard right >= 0 else { return nil }
        let point = CGFloat(scale)
        return CGRect(
            x: CGFloat(left) / point, y: CGFloat(top) / point, width: CGFloat(right + 1 - left) / point,
            height: CGFloat(bottom + 1 - top) / point)
    }

    /// Whether the pixel is the color, as it is in the picture's look, within what drawing it rounds off.
    func shows(_ color: ColorResource, x: Int, y: Int) -> Bool {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        let traits = UITraitCollection { traits in
            traits.userInterfaceStyle = look.style
            traits.accessibilityContrast = look.contrast
        }
        UIColor(resource: color).resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: nil)
        let pixel = bytes[((y * width + x) * 4)...].prefix(3)
        return zip(pixel, [red, green, blue]).allSatisfy { abs(CGFloat($0) - $1 * 255) <= 2 }
    }
}
