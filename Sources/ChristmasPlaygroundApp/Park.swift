import AppKit
import ImageIO
import QuartzCore

@MainActor
final class Park {
    static let size = CGSize(width: 5056*0.3, height: 3392*0.3)
    let scene = CALayer()
    var hover: Ride?
    private var groups = [Ride:CALayer]()
    private var scales = [Ride:CGFloat]()
    private var images = [String:CGImage]()
    private let dir: URL
    private let layout: [String:[CGFloat]]
    private var clock = 0.0, wheelTime = 0.0, ponyTime = 0.0, cupTime = 0.0, distance = 0.0
    private var rolling = true, riding = false, cupsRunning = true, coasterRunning = false, lit = false
    private var jump = -10.0, trot = -10.0, step = 0.0
    let shop = Shop()
    private var trains = [CALayer]()
    private var rims = [CALayer]()
    private var cars = [(CALayer,CALayer)]()
    private var ponies = [(CALayer,CALayer)]()
    private var cups = [(CALayer,CALayer)]()
    private var birds = [(CALayer,CGPoint)]()
    private var legs = [CALayer]()
    private var mist = [CALayer]()
    private let windowLight = CALayer()
    private let audio: ParkAudio?
    init(audio: ParkAudio? = nil) {
        self.audio = audio
        let bundled = Bundle.main.resourceURL!.appendingPathComponent("ChristmasPlayground_ChristmasPlaygroundApp.bundle/Layers")
        dir = FileManager.default.fileExists(atPath: bundled.path) ? bundled : Bundle.module.resourceURL!.appendingPathComponent("Layers")
        layout = try! JSONDecoder().decode([String:[CGFloat]].self, from: Data(contentsOf: dir.appendingPathComponent("layout.json")))
        scene.anchorPoint = .zero
        scene.isGeometryFlipped = true
        scene.bounds.size = Self.size
        let bg = CALayer()
        bg.contents = image("park.jpg")
        bg.frame = scene.bounds
        scene.addSublayer(bg)
        for ride in Ride.allCases {
            let group = CALayer()
            group.bounds = scene.bounds
            group.anchorPoint = CGPoint(x: ride.center.x/Self.size.width,y: ride.center.y/Self.size.height)
            group.position = ride.center
            scene.addSublayer(group)
            groups[ride] = group
        }
        // All coordinates are in illustration space with a downward y axis.
        let rear = sprite("wheel", .wheel)
        rear.position = CGPoint(x:255,y:307)
        rear.opacity = 0.44
        for index in [0,1,2,3,4,5,6,8,9,7,8,9,10,3] {
            let car = sprite(String(format:"car%02d",index), .wheel)
            car.anchorPoint.y = 8/car.bounds.height
            let light = CALayer()
            light.frame = CGRect(x: 8,y:car.bounds.height-24,width:car.bounds.width-16,height:14)
            glow(light, radius: 7)
            car.addSublayer(light)
            cars.append((car,light))
        }
        let front = sprite("wheel", .wheel)
        front.position = CGPoint(x:289,y:301)
        rims = [rear,front]
        for name in ["support","hub"] {
            let part = sprite(name, .wheel)
            part.position.x -= 18
            part.position.y -= 5
        }
        sprite("cabin", .cabin)
        windowLight.frame = CGRect(x:379,y:602,width:68,height:26)
        glow(windowLight,radius:11)
        groups[.cabin]!.addSublayer(windowLight)
        sprite("tea-deck", .cups)
        sprite("tea-post", .cups).zPosition = 2
        for i in [0,1,2,3,1,2] { cups.append((sprite("cup\(i)", .cups),sprite("pole", .cups))) }
        sprite("gingerbread", .cups).zPosition = 6
        sprite("ice", .ice)
        for i in 0..<3 {
            let bird = sprite("penguin\(i)", .ice)
            bird.anchorPoint.y = 0.88
            bird.position.y += bird.bounds.height*0.38
            birds.append((bird,bird.position))
        }
        sprite("sleigh",.sleigh)
        for i in 0..<4 {
            let leg = sprite("leg\(i)",.sleigh)
            leg.anchorPoint.y = 0.10
            leg.position.y -= leg.bounds.height*0.40
            legs.append(leg)
        }
        sprite("horse",.sleigh)
        for _ in 0..<5 {
            let puff = CALayer()
            puff.bounds.size = .init(width:14,height:10)
            glow(puff,radius:5,color:.white)
            groups[.sleigh]!.addSublayer(puff)
            mist.append(puff)
        }
        sprite("floor", .carousel)
        sprite("drum", .carousel).zPosition = 3
        for name in ["red","blue","brown","red","blue","brown","blue","brown"] {
            ponies.append((sprite("pony-"+name,.carousel),sprite("pole",.carousel)))
        }
        sprite("canopy", .carousel).zPosition = 8
        for name in ["engine","coach","tail","engine","coach","tail"] {
            let car = sprite(name, .coaster)
            car.anchorPoint = CGPoint(x:0.5,y:0.96)
            trains.append(car)
        }
        sprite("foreground", nil)
        sprite("bakery", .bakery)
        sprite("hut", .hut)
        scene.addSublayer(shop.backdrop)
        advance(0)
    }

    private func glow(_ layer: CALayer, radius: CGFloat, color: NSColor = .init(srgbRed: 1,green: 0.78,blue: 0.25,alpha: 1)) {
        layer.backgroundColor = color.cgColor
        layer.cornerRadius = layer.bounds.height/2
        layer.shadowColor = color.cgColor
        layer.shadowOffset = .zero
        layer.shadowOpacity = 1
        layer.shadowRadius = radius
    }
    private func image(_ name: String) -> CGImage {
        if let found = images[name] { return found }
        let source = CGImageSourceCreateWithURL(dir.appendingPathComponent(name) as CFURL,nil)!
        let loaded = CGImageSourceCreateImageAtIndex(source,0,nil)!
        images[name] = loaded
        return loaded
    }
    @discardableResult private func sprite(_ name: String, _ ride: Ride?) -> CALayer {
        let layer = CALayer()
        layer.contents = image(name+".png")
        layer.minificationFilter = .trilinear
        let rect = layout[name]!.map { $0 * 0.3 }
        layer.frame = CGRect(x:rect[0],y:rect[1],width:rect[2],height:rect[3])
        (ride.flatMap { groups[$0] } ?? scene).addSublayer(layer)
        return layer
    }
    private func target(_ point: CGPoint) -> Ride? {
        let ride = Ride.hit(point)
        if ride == .carousel || ride == .bakery || ride == .hut { return ride }
        for car in trains where car.bounds.contains(car.convert(point,from:scene)) { return .coaster }
        return ride
    }
    func move(_ point: CGPoint?) {
        hover = shop.visible ? nil : point.flatMap { target($0) }
        if shop.visible { shop.hover(point) }
    }
    func press(_ point: CGPoint) {
        if shop.visible {
            let hadOrder = shop.order != nil
            shop.click(point)
            if !hadOrder && shop.order != nil { audio?.playShopSparkle() }
        }
        else if let ride = target(point) { click(ride) }
    }
    func click(_ ride: Ride) {
        switch ride {
        case .bakery, .hut:
            hover = nil
            audio?.playShopBell()
            shop.open(ride,image:image)
        case .wheel: rolling.toggle()
        case .carousel:
            riding.toggle()
            audio?.carousel(running: riding)
        case .coaster:
            coasterRunning.toggle()
            audio?.coaster(running: coasterRunning)
        case .cups:
            cupsRunning.toggle()
            audio?.playCupClick()
        case .cabin: lit.toggle()
        case .ice:
            jump = clock
            audio?.playPenguinChirp()
        case .sleigh:
            trot = clock
            audio?.playHorseStep()
        }
    }

    func advance(_ dt: Double) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        clock += dt
        if rolling { wheelTime += dt }
        if riding { ponyTime += dt }
        shop.advance(dt)
        if coasterRunning { distance += dt*105 }
        if cupsRunning { cupTime += dt }
        for (key, layer) in groups {
            let scale = scales[key] ?? 1
            let amount = key == .bakery || key == .hut ? 1.034 : 1.047
            let target = hover == key ? amount : 1.0
            let s = target+(scale-target)*exp(-dt*15)
            scales[key] = s
            if key != .coaster { layer.setAffineTransform(.init(scaleX:s,y:s)) }
        }
        let angle = wheelTime * .pi / 13
        // Project a circular rotation back into the painted ellipse. This
        // keeps the outer rail stationary in outline and the cabins upright.
        let ratio = 214.0/260
        let rot = CGAffineTransform(a:cos(angle),b:sin(angle)/ratio,c:-sin(angle)*ratio,d:cos(angle),tx:0,ty:0)
        for rim in rims { rim.setAffineTransform(rot) }
        for (index,pair) in cars.enumerated() {
            let (car,light) = pair
            let phase = 2 * .pi * Double(index)/Double(cars.count)
            let t = angle + phase - 1.93
            car.position = CGPoint(x:272+212*cos(t),y:304+255*sin(t))
            light.opacity = Float(0.55 * pow(max(0,cos(wheelTime*1.8-phase)),6))
        }
        for (index,pair) in ponies.enumerated() {
            let (pony,pole) = pair
            let t = ponyTime * 0.59 + Double(index) * .pi/4 - 0.29
            let depth = cos(t)
            let x = 965+154*sin(t)
            let y = 670+16*depth
            let s = 0.83+depth*0.19
            pony.position = CGPoint(x:x,y:y+5*sin(t*3+Double(index)))
            pony.zPosition = 3+depth*2
            let width = 0.72+abs(depth)*0.28
            pony.setAffineTransform(.init(scaleX: width*s*(depth < 0 ? -1 : 1),y:s))
            pole.frame = CGRect(x:x-3.5,y:546,width:7,height:y-546)
            pole.zPosition = pony.zPosition-0.02
        }
        for (i,car) in trains.enumerated() {
            let small = i >= 3
            let offset = small ? Double(Track.path.count)*0.375 : 0.0
            let s = distance+offset-Double(i%3)*(small ? 42 : 58)
            let a=Track.point(s-16), b=Track.point(s+16)
            let dx=b.x-a.x, dy=b.y-a.y
            let steep = atan2(dy*(dx<0 ? -1 : 1),max(13,abs(dx)))
            let size = (small ? 0.68 : 0.96) * (scales[.coaster] ?? 1)
            car.position = Track.point(s)
            car.position.y += small ? 3 : 1
            let yaw = (dx<0 ? 1.0 : -1.0)*min(1,abs(dx)/14)
            car.setAffineTransform(CGAffineTransform(rotationAngle:steep).scaledBy(x:size*yaw,y:size))
        }
        for (index,pair) in cups.enumerated() {
            let (cup,pole) = pair
            let t = cupTime*0.32 + Double(index) * .pi/3 - 1.55
            let x = 179+85*sin(t), y = 649+12*cos(t)
            let s = 0.92+0.12*cos(t)
            cup.position = CGPoint(x:x,y:y)
            cup.zPosition = 2+cos(t)
            cup.setAffineTransform(.init(scaleX:s*(0.86+0.14*cos(cupTime*2.6)),y:s))
            pole.frame = CGRect(x:x-2.3,y:577,width:4.6,height:y-577)
            pole.zPosition = cup.zPosition-0.03
        }
        for (index,pair) in birds.enumerated() {
            let t = max(0,min(1,(clock-jump-Double(index)*0.1)/1.4))
            let (bird,point) = pair
            let wobble = 0.05*sin(clock*2+Double(index)) + 0.19*sin(t*4 * .pi)
            bird.position = CGPoint(x:point.x+12*sin(2 * .pi*t),y:point.y-15*max(0,sin(2 * .pi*t)))
            bird.setAffineTransform(.init(rotationAngle:wobble))
        }
        let moving = clock-trot < 2
        step += dt * (moving ? 7 : 2.3)
        for (i,leg) in legs.enumerated() {
            let a = sin(step+Double(i)*Double.pi)*(moving ? 0.21 : 0.08)
            leg.setAffineTransform(.init(rotationAngle:a))
        }
        for (i,puff) in mist.enumerated() {
            let t = (clock*0.48+Double(i)*0.2).truncatingRemainder(dividingBy:1)
            puff.position = CGPoint(x:428-t*34,y:825-27*t*t)
            puff.setAffineTransform(.init(scaleX:0.45+t*1.8,y:0.45+t))
            puff.opacity = Float(sin(t * .pi) * (moving ? 0.74 : 0.31))
        }
        windowLight.opacity = lit ? 0.33 : 0
    }
}

extension Park {
    // Exercise the same layer tree and controls without capturing the user's desktop.
    func preview(at url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for key in Ride.allCases { precondition(Ride.hit(key.center) == key) }
        let context = CGContext(data:nil,width:1518,height:1018,bitsPerComponent:8,bytesPerRow:0,
                                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.scaleBy(x:1518/Self.size.width,y:1018/Self.size.height)
        let host = CALayer()
        host.bounds.size = Self.size
        host.addSublayer(scene)
        try validateControls()
        for n in 0..<210 {
            switch n {
            case 0: press(Ride.coaster.center)
            case 14: press(Ride.cups.center)
            case 28: press(.init(x:1220,y:280))
            case 39: press(Ride.cups.center); press(Ride.coaster.center)
            case 45: move(Ride.bakery.center)
            case 54: press(Ride.bakery.center)
            case 66: move(.init(x:513,y:406))
            case 77: press(.init(x:513,y:406))
            case 97: press(shop.donePoint)
            case 110: press(.init(x:100,y:430))
            case 118: move(Ride.hut.center)
            case 128: press(Ride.hut.center)
            case 140: move(.init(x:513,y:635))
            case 151: press(.init(x:513,y:635))
            case 180: press(shop.donePoint)
            case 193: press(.init(x:100,y:430))
            default: break
            }
            advance(1/20)
            precondition(n != 33 || (!coasterRunning && !cupsRunning))
            precondition(n != 80 || shop.order == 0)
            precondition(n != 156 || (shop.order == 3 && shop.steamVisible))
            precondition(n != 114 || shop.store == nil)
            precondition(n != 109 || shop.shelfRestored)
            precondition(n != 192 || (shop.shelfRestored && shop.store == .hut))
            host.render(in: context)
            let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
            let data = bitmap.representation(using:.jpeg,properties:[.compressionFactor:0.93])!
            try data.write(to:url.appendingPathComponent(String(format:"%03d.jpg",n)))
        }
    }
}

extension Park {
    func checkWindowHover(_ ride: Ride) {
        guard hover == ride else { FileHandle.standardError.write(Data("Hover mismatch expected \(ride) got \(String(describing:hover))\n".utf8)); preconditionFailure() }
        guard (scales[ride] ?? 1) > 1.03 else { FileHandle.standardError.write(Data("Hover scale mismatch \(ride) \(scales[ride] ?? -1)\n".utf8)); preconditionFailure() }
    }
    func checkWindowState(ride: Ride, paused: Bool) {
        precondition(hover == ride)
        switch ride {
        case .cups: precondition(cupsRunning != paused)
        case .coaster: precondition(coasterRunning != paused)
        default: preconditionFailure()
        }
    }
    func validateControls() throws {
        let other = Park()
        for ride in [Ride.cups,.coaster] {
            let parts = ride == .cups ? other.cups.flatMap { [$0.0,$0.1] } : other.trains
            if ride == .coaster { other.press(ride.center) }
            other.advance(0.3)
            other.press(ride.center)
            let old = parts.map { $0.frame }
            other.advance(0.45)
            precondition(parts.map { $0.frame } == old)
            other.press(ride.center)
            other.advance(0.45)
            precondition(parts.map { $0.frame } != old)
        }
        for store in [Ride.bakery,.hut] {
            other.move(store.center)
            other.advance(0.5)
            precondition(other.scales[store]! > 1.03)
            other.press(store.center)
            other.advance(0.4)
            for i in 0..<6 {
                other.press(other.shop.scenePoint(forProduct:i))
                other.advance(0.82)
                precondition(other.shop.order == i && other.shop.heroExpanded && other.shop.messageVisible)
                precondition(other.shop.steamVisible == (store == .hut))
                other.advance(10)
                precondition(other.shop.order == i)
                other.press(other.shop.donePoint)
                other.advance(0.25)
                precondition(other.shop.order == i)
                other.advance(0.40)
                precondition(other.shop.shelfRestored && other.shop.store == store)
            }
            other.press(.zero)
            other.advance(0.5)
            precondition(!other.shop.visible)
        }
    }
}
