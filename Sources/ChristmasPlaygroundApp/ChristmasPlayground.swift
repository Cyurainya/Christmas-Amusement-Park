import AppKit
import QuartzCore

@main @MainActor
enum ChristmasPlayground {
    static func main() throws {
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--preview" {
            try Park().preview(at: URL(fileURLWithPath: CommandLine.arguments[2]))
            return
        }
        let app = NSApplication.shared
        #if DEBUG
        if CommandLine.arguments.contains("--check-window") {
            ParkView.checkWindow()
            return
        }
        if CommandLine.arguments.contains("--check-audio") {
            ParkAudio.check()
            return
        }
        #endif
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

enum Ride: CaseIterable {
    case wheel, cups, cabin, ice, sleigh, coaster, carousel, bakery, hut
    var center: CGPoint {
        switch self {
        case .wheel: .init(x: 272, y: 301)
        case .cups: .init(x: 180, y: 595)
        case .cabin: .init(x: 402, y: 611)
        case .ice: .init(x: 86, y: 739)
        case .sleigh: .init(x: 384, y: 827)
        case .carousel: .init(x: 965, y: 570)
        case .coaster: .init(x: 1125, y: 330)
        case .bakery: .init(x: 724, y: 822)
        case .hut: .init(x: 1247, y: 810)
        }
    }

    static func hit(_ p: CGPoint) -> Self? {
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Bool {
            CGRect(x: x, y: y, width: w, height: h).contains(p)
        }
        if box(590,732,278,192) || box(628,685,141,50) || box(624,917,199,30) { return .bakery }
        if box(1106,698,278,214) || box(1165,671,200,45) { return .hut }
        if box(15,685,143,102) { return .ice }
        if box(52,540,251,167) || box(114,492,137,55) || box(165,465,35,32) { return .cups }
        if box(349,565,106,87) { return .cabin }
        if box(211,718,176,154) || box(424,787,134,141) { return .sleigh }
        if Track.hit(p) { return .coaster }
        if box(789,540,339,214) || box(757,481,412,75)
            || (p.y > 327 && p.y < 486 && abs(p.x-972) < max(22,(p.y-387)*1.8)) { return .carousel }
        if hypot((p.x-272)/251, (p.y-320)/293) <= 1 { return .wheel }
        return nil
    }
}

@MainActor
final class ParkView: NSView {
    private let park: Park
    private var timer: Timer?
    private var last = CACurrentMediaTime()
    private var tracking: NSTrackingArea?
    private var scaleX: CGFloat = 1
    private var scaleY: CGFloat = 1

    init(frame: NSRect, audio: ParkAudio? = nil) {
        park = Park(audio: audio)
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.addSublayer(park.scene)
    }
    required init?(coder: NSCoder) { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate()
        guard window != nil else { return }
        last = CACurrentMediaTime()
        let tick = Timer(timeInterval: 1/30, target: self, selector: #selector(refresh), userInfo: nil, repeats: true)
        RunLoop.main.add(tick, forMode: .common)
        timer = tick
    }

    override func layout() {
        super.layout()
        // Keep the entire artwork and all controls visible on wide screens.
        scaleX = bounds.width / Park.size.width
        scaleY = bounds.height / Park.size.height
        if scaleY > 0 { park.shop.aspect = scaleX/scaleY }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        park.scene.setAffineTransform(.init(scaleX: scaleX, y: scaleY))
        CATransaction.commit()
    }

    @objc private func refresh() {
        let now = CACurrentMediaTime()
        defer { last = now }
        if window?.isVisible == true { park.advance(min(0.1,now-last)) }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.inVisibleRect,.activeAlways,.mouseEnteredAndExited,.mouseMoved], owner: self)
        addTrackingArea(area)
        tracking = area
    }
    private func point(_ event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return .init(x: p.x/scaleX, y: (bounds.height-p.y)/scaleY)
    }
    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 && park.shop.visible { park.shop.dismiss() }
        else { super.keyDown(with:event) }
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseMoved(with event: NSEvent) { park.move(point(event)) }
    override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }
    override func mouseExited(with event: NSEvent) { park.move(nil) }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        park.press(point(event))
    }
}

#if DEBUG
extension ParkView {
    static func checkWindow() {
        let frame = CGRect(x:0,y:0,width:1440,height:900)
        let window = NSWindow(contentRect:frame,styleMask:.borderless,backing:.buffered,defer:false)
        let view = ParkView(frame:frame)
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        func event(_ point: CGPoint, _ kind: NSEvent.EventType) {
            let location = CGPoint(x:point.x*view.scaleX,y:frame.height-point.y*view.scaleY)
            let event = NSEvent.mouseEvent(with:kind,location:location,modifierFlags:[],timestamp:CACurrentMediaTime(),windowNumber:window.windowNumber,context:nil,eventNumber:0,clickCount:1,pressure:1)!
            if kind == .mouseMoved { view.mouseMoved(with:event) }
            if kind == .leftMouseDown { view.mouseDown(with:event) }
        }
        func hover(_ point: CGPoint) {
            event(point,.mouseMoved)
            view.park.advance(0.4)
            if view.park.hover != nil && view.park.hover != Ride.hit(point) { print("unexpected",point,view.park.hover as Any) }
        }
        func mouse(_ point: CGPoint) {
            hover(point)
            event(point,.leftMouseDown)
            view.park.advance(0.4)
        }
        for ride in Ride.allCases {
            hover(ride.center)
            view.park.checkWindowHover(ride)
        }
        for ride in [Ride.cups,.coaster] {
            for run in [0,1] {
                mouse(ride.center)
                view.park.checkWindowState(ride:ride,paused:(run==0) == (ride == .cups))
            }
        }
        // This point lies on the exposed lower section of the rail, away from
        // both drawn trains. Clicking the rail must still start the coaster.
        let emptyTrack = CGPoint(x:970,y:470)
        precondition(Track.hit(emptyTrack))
        mouse(emptyTrack)
        view.park.checkWindowState(ride:.coaster,paused:false)
        mouse(emptyTrack)
        view.park.checkWindowState(ride:.coaster,paused:true)
        for store in [Ride.bakery,.hut] {
            mouse(store.center)
            precondition(view.park.shop.store == store)
            for i in 0..<6 {
                mouse(view.park.shop.scenePoint(forProduct:i))
                view.park.advance(0.5)
                precondition(view.park.shop.order == i)
                precondition(view.park.shop.heroExpanded && view.park.shop.messageVisible && view.park.shop.doneVisible)
                precondition(view.park.shop.steamVisible == (store == .hut))
                // The detail waits for the explicit finish action, including
                // when an empty point on the scene is clicked.
                view.park.advance(10)
                precondition(view.park.shop.order == i)
                mouse(.zero)
                precondition(view.park.shop.order == i)
                mouse(view.park.shop.donePoint)
                view.park.advance(0.7)
                precondition(view.park.shop.shelfRestored)
                precondition(view.park.shop.visible && view.park.shop.store == store)
            }
            mouse(.zero)
            precondition(!view.park.shop.visible)
        }
        window.contentView = nil
        print("AppKit mouse handlers passed at 1440 x 900: all 9 hover targets, two rides including an empty track segment, 12 items held open, finish buttons returning all products to the shelf")
    }
}
#endif
