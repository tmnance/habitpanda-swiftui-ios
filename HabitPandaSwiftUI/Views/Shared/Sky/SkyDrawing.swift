import SwiftUI

/// One sky, filling whatever size it's given: the sky itself, the sun or moon, clouds or stars, far peaks in mist on
/// the horizon, and hills along the foot.
///
/// It's one opaque canvas, drawn again only when one of these values, the theme, or its size changes. Everything in
/// front of it, such as the grid as it scrolls, moves over the finished picture.
///
/// It was drawn 402 by 874, with a top bar that ends 116 down. On another width the land and the mist stretch across,
/// and what stands in the sky or on the land (the sun, clouds, stars, and trees) keeps its size and moves with them.
/// Heights are never stretched: the upper sky hangs from the horizon, with the stars and birds from the top bar, the
/// hills lie along the foot, and the page's color between them takes up the difference.
struct SkyDrawing: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let hour: SkyHour
    let screen: SkyScreen
    /// How far down the drawing the horizon is.
    let horizon: CGFloat
    /// How far down the drawing the top bar ends.
    let barBottom: CGFloat
    /// Whether nothing stands on the horizon, no grid and no card. The land then goes on down from the tree line into
    /// mist, over the clouds and stars there, which would otherwise be cut by its edge.
    var isOpen = false

    var body: some View {
        let colors = SkyColors.colors(of: hour, in: colorScheme)
        let isDark = colorScheme == .dark
        let showsBirds = screen.showsBirds(at: dynamicTypeSize)
        Canvas(opaque: true) { context, size in
            SkyPainter(
                hour: hour, screen: screen, colors: colors, isDark: isDark, horizon: horizon, barBottom: barBottom,
                isOpen: isOpen, showsBirds: showsBirds, size: size
            )
            .paint(context)
        }
    }
}

private struct SkyPainter {
    let hour: SkyHour
    let screen: SkyScreen
    let colors: SkyColors
    let isDark: Bool
    let horizon: CGFloat
    let barBottom: CGFloat
    let isOpen: Bool
    let showsBirds: Bool
    let size: CGSize

    /// How much wider the drawing is than the one its shapes are for.
    private var stretch: CGFloat { size.width / SkyShapes.width }
    /// Where the strip with the peaks starts, whose bottom is the horizon.
    private var peaksTop: CGFloat { horizon - SkyShapes.horizonHeight }
    private var footTop: CGFloat { size.height - SkyShapes.footHeight }
    /// The top of the drawing, for what hangs from the horizon.
    private var skyTop: CGFloat { horizon - screen.drawnHorizon }
    /// The same for what hangs from the top bar, which a horizon farther down doesn't move. The sky's colors start here
    /// too, and stretch down to the horizon: its top is too dark in the evening for the small words of a tall name.
    private var barTop: CGFloat { barBottom - SkyScreen.drawnBarBottom }

    private var sun: CGPoint {
        let sun = screen.sun(at: hour)
        return CGPoint(x: sun.x * stretch, y: horizon - sun.y)
    }

    /// The side of a peak the light falls on: 1 for the right, and -1 for the left.
    private var lightSide: CGFloat { screen.sun(at: hour).x < SkyShapes.width / 2 ? -1 : 1 }

    func paint(_ context: GraphicsContext) {
        paintSky(context)
        paintGlow(context)
        if screen.showsSun {
            paintSun(context)
        }
        var aloft = context
        if isOpen {
            aloft.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: horizon)))
        }
        switch hour {
        case .morning: paintMorningClouds(aloft)
        case .afternoon: paintAfternoonClouds(aloft)
        case .evening: paintStars(aloft)
        }
        if showsBirds, let bird = colors.bird {
            paintBirds(bird, context)
        }
        paintPeaks(context)
        if isOpen {
            paintLandInMist(context)
        }
        paintLowPeaks(context)
        paintHills(context)
    }

    // MARK: - The sky

    private func paintSky(_ context: GraphicsContext) {
        let everything = Path(CGRect(origin: .zero, size: size))
        let sky = Gradient(stops: [
            .init(color: colors.top, location: 0),
            .init(color: colors.middle, location: 130 / 520),
            .init(color: Color.page.mix(with: colors.low, by: 0.7, in: .device), location: 300 / 520),
            .init(color: .page, location: 1),
        ])
        context.fill(
            everything,
            with: .linearGradient(sky, startPoint: CGPoint(x: 0, y: barTop), endPoint: CGPoint(x: 0, y: skyTop + 520)))

        // A breath of the horizon's color again, low on the page and behind the hills.
        let breath = Color.page.mix(with: colors.low, by: isDark ? 0.8 : 0.9, in: .device)
        let band = CGRect(x: 0, y: size.height - 404, width: size.width, height: 250)
        context.fill(
            Path(band),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: breath.opacity(0), location: 0), .init(color: breath, location: 0.78),
                    .init(color: breath.opacity(0), location: 1),
                ]), startPoint: band.origin, endPoint: CGPoint(x: 0, y: band.maxY)))
    }

    /// Around the sun. By evening it's the last of the light, low at the right, and the moon has only its halo.
    private func paintGlow(_ context: GraphicsContext) {
        let center = hour == .evening ? CGPoint(x: 372 * stretch, y: horizon) : sun
        var context = context
        context.translateBy(x: center.x, y: center.y)
        context.scaleBy(x: 1, y: 150 / 190)
        context.fill(
            circle(at: .zero, radius: 190),
            with: .radialGradient(
                Gradient(colors: [colors.glow, colors.glow.opacity(0)]), center: .zero, startRadius: 0, endRadius: 190))
    }

    private func paintSun(_ context: GraphicsContext) {
        switch hour {
        case .morning, .afternoon:
            let radii: (halo: CGFloat, inner: CGFloat, sun: CGFloat) =
                hour == .morning ? (30, 21, 13) : (33, 23, 14.5)
            fill(circle(at: sun, radius: radii.halo), colors.halo, isDark ? 0.5 : 0.55, in: context)
            fill(circle(at: sun, radius: radii.inner), colors.halo, isDark ? 0.6 : 0.8, in: context)
            fill(circle(at: sun, radius: radii.sun), colors.sun, in: context)
        case .evening:
            fill(circle(at: sun, radius: SkyShapes.moonHalo), colors.halo, isDark ? 0.55 : 0.6, in: context)
            fill(SkyShapes.moon.offsetBy(dx: sun.x, dy: sun.y), colors.sun, in: context)
        }
    }

    // MARK: - Clouds, stars, and birds, hung from the horizon or the top bar

    private func paintMorningClouds(_ context: GraphicsContext) {
        band(x: -30, y: 88, width: 190, height: 10, colors.litClouds[0], in: context)
        band(x: 30, y: 102, width: 160, height: 7, colors.cloud, colors.cloudOpacity * 0.8, in: context)
        band(x: 236, y: 62, width: 200, height: 10, colors.cloud, colors.cloudOpacity * 0.85, in: context)
        band(x: 280, y: 76, width: 150, height: 7, colors.litClouds[1], in: context)
        band(x: 150, y: 150, width: 230, height: 9, colors.cloud, colors.cloudOpacity * 0.75, in: context)
        band(x: -40, y: 190, width: 180, height: 8, colors.cloud, colors.cloudOpacity * 0.6, in: context)
        cloud(SkyShapes.smallCloud, x: 300, y: 40, scale: 0.62, in: context)
        cloud(SkyShapes.smallCloud, x: 96, y: 58, scale: 0.5, in: context)
    }

    private func paintAfternoonClouds(_ context: GraphicsContext) {
        cloud(SkyShapes.cloud, x: 312, y: 54, scale: 0.9, in: context)
        cloud(SkyShapes.smallCloud, x: 66, y: 104, scale: 0.74, in: context)
        cloud(SkyShapes.smallCloud, x: 120, y: 40, scale: 0.46, in: context)
        cloud(SkyShapes.cloud, x: 238, y: 180, scale: 0.9, in: context)
        cloud(SkyShapes.smallCloud, x: 8, y: 196, scale: 0.7, in: context)
        cloud(SkyShapes.smallCloud, x: 330, y: 214, scale: 0.6, in: context)
    }

    private func paintStars(_ context: GraphicsContext) {
        for star in SkyStar.onScreen(screen) {
            let y = barTop + star.y
            switch star.kind {
            case .dot(let radius):
                fill(
                    circle(at: CGPoint(x: star.x * stretch, y: y), radius: radius),
                    isDark ? SkyColors.darkStar : SkyColors.lightStar, in: context)
            case .fourPoints(let scale, let opacity):
                fill(
                    stand(SkyShapes.twinkle, x: star.x, y: y, scale: scale),
                    isDark ? SkyColors.darkTwinkle : SkyColors.lightTwinkle, isDark ? opacity : 1, in: context)
            }
        }
        band(x: -20, y: 126, width: 170, height: 9, colors.cloud, colors.cloudOpacity * 0.8, in: context)
        band(x: 40, y: 138, width: 150, height: 7, colors.cloudShade, colors.cloudShadeOpacity * 0.7, in: context)
        band(x: 250, y: 100, width: 190, height: 10, colors.cloud, colors.cloudOpacity * 0.8, in: context)
        band(x: 214, y: 113, width: 130, height: 7, colors.litClouds[0], in: context)
        band(x: 120, y: 204, width: 200, height: 8, colors.cloud, colors.cloudOpacity * 0.6, in: context)
    }

    private func paintBirds(_ color: Color, _ context: GraphicsContext) {
        let birds: [(x: CGFloat, y: CGFloat, scale: CGFloat)] = [(188, 76, 0.9), (206, 85, 0.65)]
        for bird in birds {
            context.stroke(
                stand(SkyShapes.bird, x: bird.x, y: barTop + bird.y, scale: bird.scale), with: .color(color),
                style: StrokeStyle(lineWidth: 1.5 * bird.scale, lineCap: .round, lineJoin: .round))
        }
    }

    /// A long thin cloud.
    private func band(
        x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, _ color: Color, _ opacity: Double = 1,
        in context: GraphicsContext
    ) {
        fill(bar(x: x, y: skyTop + y, width: width, height: height), color, opacity, in: context)
    }

    /// A cloud over its shaded side, the same shape a little lower.
    private func cloud(_ shape: Path, x: CGFloat, y: CGFloat, scale: CGFloat, in context: GraphicsContext) {
        let cloud = stand(shape, x: x, y: skyTop + y, scale: scale)
        fill(cloud.offsetBy(dx: 3 * scale, dy: 4 * scale), colors.cloudShade, colors.cloudShadeOpacity, in: context)
        fill(cloud, colors.cloud, colors.cloudOpacity, in: context)
    }

    // MARK: - The land

    private func paintPeaks(_ context: GraphicsContext) {
        slopes(SkyShapes.farPeaks, colors.farPeaks, litEdge: 3.5, top: peaksTop, in: context)
        mist(x: 36, y: 126, width: 120, height: 5, 0.8, top: peaksTop, in: context)
        mist(x: 246, y: 129, width: 132, height: 5, 0.8, top: peaksTop, in: context)

        slopes(SkyShapes.middlePeaks, colors.middlePeaks, litEdge: 2.5, top: peaksTop, in: context)
        mist(x: 84, y: 136, width: 150, height: 5, top: peaksTop, in: context)
        mist(x: 268, y: 137, width: 110, height: 5, top: peaksTop, in: context)
        mist(x: -20, y: 134, width: 76, height: 5, top: peaksTop, in: context)

        fill(land(SkyShapes.nearPeaks, top: peaksTop), colors.nearPeaks, in: context)
        mist(x: 60, y: 141.5, width: 250, height: 5, 0.9, top: peaksTop, in: context)
        mist(x: 326, y: 140, width: 96, height: 4, 0.7, top: peaksTop, in: context)

        for fir in SkyShapes.treeLineFirs {
            fill(
                stand(SkyShapes.farFir, x: fir.foot.x, y: peaksTop + fir.foot.y, scale: fir.height), colors.treeLine,
                in: context)
        }
        fill(land(SkyShapes.treeLine, top: peaksTop), colors.treeLine, in: context)
    }

    /// The land in front of the tree line, which is lost in mist before any words.
    private func paintLandInMist(_ context: GraphicsContext) {
        let land = CGRect(x: 0, y: horizon, width: size.width, height: 90)
        context.fill(
            Path(land),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: colors.treeLine, location: 0),
                    .init(color: colors.treeLine.opacity(0.4), location: 0.4),
                    .init(color: colors.treeLine.opacity(0), location: 1),
                ]), startPoint: land.origin, endPoint: CGPoint(x: 0, y: land.maxY)))
    }

    /// The peaks behind the hills. In dark, where the page behind them is nearly black, they are fainter, so they
    /// don't come forward.
    private func paintLowPeaks(_ context: GraphicsContext) {
        var context = context
        context.opacity = isDark ? 0.6 : 1
        context.drawLayer { context in
            slopes(SkyShapes.lowFarPeaks, colors.farPeaks, litEdge: 3.5, top: footTop, in: context)
            mist(x: 20, y: 40, width: 170, height: 6, 0.8, top: footTop, in: context)
            mist(x: 250, y: 37, width: 130, height: 5, 0.8, top: footTop, in: context)
            slopes(SkyShapes.lowMiddlePeaks, colors.middlePeaks, litEdge: 2.5, top: footTop, in: context)
            mist(x: -20, y: 55, width: 230, height: 7, top: footTop, in: context)
            mist(x: 200, y: 52, width: 230, height: 6, top: footTop, in: context)
        }
    }

    /// Four hills, each with the trees on the crest behind it and the mist in front of them.
    private func paintHills(_ context: GraphicsContext) {
        hill(0, in: context)
        trees(SkyShapes.fir, [(300, 72, 0.5), (310, 70, 0.62), (322, 66, 0.5)], colors.hills[1], in: context)
        trees(SkyShapes.roundTree, [(92, 56, 0.5), (102, 57, 0.6), (113, 60, 0.45)], colors.hills[1], in: context)

        hill(1, in: context)
        hillMist(0, x: 150, y: 140, width: 380, height: 18, in: context)
        hillMist(1, x: 330, y: 126, width: 240, height: 12, in: context)
        trees(SkyShapes.roundTree, [(214, 150, 0.8), (228, 152, 1), (244, 151, 0.75)], colors.hills[2], in: context)
        trees(
            SkyShapes.fir, [(40, 122, 0.8), (54, 119, 1), (70, 118, 0.75), (360, 114, 0.9), (374, 113, 0.7)],
            colors.hills[2], in: context)

        hill(2, in: context)
        hillMist(2, x: 260, y: 206, width: 340, height: 16, in: context)
        trees(
            SkyShapes.roundTree, [(22, 188, 1.1), (40, 181, 1.4), (60, 177, 1), (150, 184, 0.8), (162, 187, 1)],
            colors.trees, in: context)
        trees(
            SkyShapes.fir, [(336, 190, 1.2), (354, 184, 1.5), (374, 178, 1.15), (392, 174, 1.4)], colors.trees,
            in: context)

        hill(3, in: context)
    }

    private func hill(_ index: Int, in context: GraphicsContext) {
        fill(land(SkyShapes.hills[index], top: footTop), colors.hills[index], in: context)
    }

    private func hillMist(
        _ index: Int, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, in context: GraphicsContext
    ) {
        let mist = CGRect(
            x: (x - width / 2) * stretch, y: footTop + y - height / 2, width: width * stretch, height: height)
        fill(Path(ellipseIn: mist), colors.hillMists[index], in: context)
    }

    private func trees(
        _ shape: Path, _ places: [(x: CGFloat, y: CGFloat, scale: CGFloat)], _ color: Color, in context: GraphicsContext
    ) {
        for place in places {
            fill(stand(shape, x: place.x, y: footTop + place.y, scale: place.scale), color, in: context)
        }
    }

    /// A row of peaks over the same row in the light's color, which shows along the slopes that face the light.
    private func slopes(
        _ row: Path, _ color: Color, litEdge: CGFloat, top: CGFloat, in context: GraphicsContext
    ) {
        fill(land(row, top: top), colors.litSlope, in: context)
        fill(land(row, top: top).offsetBy(dx: -litEdge * lightSide, dy: 0), color, in: context)
    }

    private func mist(
        x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, _ share: Double = 1, top: CGFloat,
        in context: GraphicsContext
    ) {
        fill(
            bar(x: x, y: top + y, width: width, height: height), colors.peakMist, colors.peakMistOpacity * share,
            in: context)
    }

    // MARK: - Shapes, in place

    /// A shape of the land, stretched across the drawing.
    private func land(_ shape: Path, top: CGFloat) -> Path {
        shape.applying(CGAffineTransform(a: stretch, b: 0, c: 0, d: 1, tx: 0, ty: top))
    }

    /// A shape that keeps its size: its place across moves with the land, and `y` is down the drawing.
    private func stand(_ shape: Path, x: CGFloat, y: CGFloat, scale: CGFloat) -> Path {
        shape.applying(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: x * stretch, ty: y))
    }

    /// A long rounded bar, stretched across with its ends still round.
    private func bar(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> Path {
        Path(
            roundedRect: CGRect(x: x * stretch, y: y, width: width * stretch, height: height), cornerRadius: height / 2,
            style: .circular)
    }

    private func circle(at center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
    }

    private func fill(_ path: Path, _ color: Color, _ opacity: Double = 1, in context: GraphicsContext) {
        context.fill(path, with: .color(color.opacity(opacity)))
    }
}
