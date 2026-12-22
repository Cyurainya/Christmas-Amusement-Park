import AppKit

@MainActor
final class Shop {
    let backdrop = CALayer()
    private let board = CALayer()
    private let spotlight = CALayer()
    private let frame = CALayer()
    private let hero = CALayer()
    private let steam = CALayer()
    private let title = CATextLayer()
    private let donePlate = CALayer()
    private let doneText = CATextLayer()
    private var sparkles = [CALayer]()
    private var products = [CALayer]()
    private var lift = [Double](repeating:0,count:6)
    private var focus: Int?
    private(set) var order: Int?
    private(set) var store: Ride?
    private var elapsed = 0.0
    private var reveal = 0.0
    private var heroScale = 0.0
    private var isReturning = false
    private var returnElapsed = 0.0
    private var returnStart = CGPoint.zero
    private var returnTarget = CGPoint.zero
    private var returnScale = 1.0
    private var returnSteam: Float = 0
    private var isDrink = false
    private var names = [String]()
    var aspect = 1.0
    var visible: Bool { store != nil || reveal > 0 }
    var steamVisible: Bool { steam.opacity > 0.08 }
    var heroExpanded: Bool { heroScale > 1.4 }
    var messageVisible: Bool { title.opacity > 0.8 }
    var doneVisible: Bool { doneText.opacity > 0.8 }
    var shelfRestored: Bool { order == nil && board.opacity == 1 && hero.opacity == 0 && products.allSatisfy { $0.opacity == 1 } }
    var donePoint: CGPoint { backdrop.convert(donePlate.position,to:backdrop.superlayer) }

    private let bakeryNames = ["肉桂卷","糖霜曲奇","红绿糖粒甜甜圈","苹果派","黄油圣诞小饼干","水果挞"]
    private let drinkNames = ["经典热可可","香草热牛奶","香料热苹果酒","薄荷热巧克力","肉桂香梨茶","无酒精黄油热饮"]

    init() {
        backdrop.bounds.size = Park.size
        backdrop.position = CGPoint(x:Park.size.width/2,y:Park.size.height/2)
        backdrop.backgroundColor = NSColor(srgbRed:0.15,green:0.06,blue:0.14,alpha:0.40).cgColor
        backdrop.isHidden = true
        board.bounds.size = .init(width:800,height:644)
        board.shadowOpacity = 0.45
        board.shadowRadius = 24
        board.shadowOffset = .init(width:0,height:16)
        backdrop.addSublayer(board)
        for i in 0..<6 {
            let item = CALayer()
            item.bounds.size = .init(width:220,height:150)
            item.position = Self.point(i)
            item.minificationFilter = .trilinear
            products.append(item)
            board.addSublayer(item)
        }
        let center = CGPoint(x:Park.size.width/2,y:Park.size.height/2-28)
        spotlight.bounds.size = .init(width:570,height:456)
        spotlight.position = center
        spotlight.cornerRadius = 38
        spotlight.backgroundColor = NSColor(srgbRed:0.20,green:0.09,blue:0.15,alpha:0.96).cgColor
        spotlight.borderWidth = 1.4
        spotlight.borderColor = NSColor(srgbRed:0.89,green:0.65,blue:0.39,alpha:0.8).cgColor
        spotlight.shadowColor = NSColor.black.cgColor
        spotlight.shadowOpacity = 0.42
        spotlight.shadowRadius = 29
        spotlight.shadowOffset = .init(width:0,height:-9)
        spotlight.opacity = 0
        backdrop.addSublayer(spotlight)
        frame.bounds.size = .init(width:410,height:320)
        frame.position = CGPoint(x:center.x,y:center.y-13)
        frame.cornerRadius = 22
        frame.backgroundColor = NSColor(srgbRed:0.93,green:0.78,blue:0.57,alpha:0.10).cgColor
        frame.borderWidth = 1.4
        frame.borderColor = NSColor(srgbRed:0.93,green:0.77,blue:0.51,alpha:0.86).cgColor
        frame.opacity = 0
        backdrop.addSublayer(frame)
        hero.bounds.size = .init(width:320,height:224)
        hero.position = CGPoint(x:center.x,y:center.y-35)
        hero.shadowColor = NSColor(srgbRed:0.97,green:0.74,blue:0.37,alpha:1).cgColor
        hero.shadowOpacity = 0.32
        hero.shadowRadius = 20
        hero.opacity = 0
        backdrop.addSublayer(hero)
        steam.bounds.size = .init(width:104,height:94)
        steam.contentsGravity = .resizeAspect
        steam.opacity = 0
        backdrop.addSublayer(steam)
        title.bounds = .init(x:0,y:0,width:460,height:52)
        title.position = CGPoint(x:center.x,y:center.y-230)
        title.alignmentMode = .center
        title.contentsScale = 2
        title.opacity = 0
        backdrop.addSublayer(title)
        donePlate.bounds.size = .init(width:190,height:48)
        donePlate.position = CGPoint(x:center.x,y:center.y+212)
        donePlate.cornerRadius = 24
        donePlate.backgroundColor = NSColor(srgbRed:0.20,green:0.08,blue:0.14,alpha:0.94).cgColor
        donePlate.borderWidth = 1.2
        donePlate.borderColor = NSColor(srgbRed:0.91,green:0.72,blue:0.45,alpha:0.95).cgColor
        donePlate.shadowColor = NSColor.black.cgColor
        donePlate.shadowOpacity = 0.35
        donePlate.shadowRadius = 10
        donePlate.shadowOffset = .init(width:0,height:-2)
        donePlate.opacity = 0
        backdrop.addSublayer(donePlate)
        doneText.bounds = .init(x:0,y:0,width:190,height:44)
        doneText.position = donePlate.position
        doneText.alignmentMode = .center
        doneText.contentsScale = 2
        doneText.string = NSAttributedString(string:"× 享受完毕", attributes:[
            .font:NSFont(name:"Songti SC",size:20) ?? NSFont.systemFont(ofSize:20,weight:.medium),
            .foregroundColor:NSColor(srgbRed:1,green:0.90,blue:0.70,alpha:1)])
        doneText.opacity = 0
        backdrop.addSublayer(doneText)
        for _ in 0..<8 {
            let layer = CALayer()
            layer.bounds.size = .init(width:21,height:21)
            sparkles.append(layer)
            backdrop.addSublayer(layer)
        }
    }

    static func point(_ i:Int)->CGPoint {
        CGPoint(x:166+234*(i%3),y:237+218*(i/3))
    }

    func open(_ ride:Ride,image:(String)->CGImage) {
        store=ride
        focus=nil
        order=nil
        heroScale=0
        elapsed=0
        isReturning=false
        returnElapsed=0
        donePlate.opacity=0
        doneText.opacity=0
        title.opacity=0
        isDrink=ride == .hut
        names=isDrink ? drinkNames : bakeryNames
        board.contents=image(isDrink ? "shelf1.png" : "shelf0.png")
        for (i,p) in products.enumerated() {
            p.contents=image((isDrink ? "drink" : "bake")+String(i)+".png")
            lift[i]=0
            p.opacity=1
        }
        steam.contents=image("steam.png")
        for sparkle in sparkles { sparkle.contents=image("spark.png") }
    }

    func dismiss() { if order != nil { finishDetail() } else { close() } }

    func close() { store=nil; focus=nil; order=nil; isReturning=false; donePlate.opacity=0; doneText.opacity=0 }
    func scenePoint(forProduct index:Int)->CGPoint {
        board.convert(Self.point(index),to:backdrop)
    }

    private func product(at p:CGPoint)->Int? {
        for i in products.indices {
            let c=Self.point(i)
            if abs(p.x-c.x)<112 && p.y>c.y-77 && p.y<c.y+129 { return i }
        }
        return nil
    }

    func hover(_ scenePoint:CGPoint?) {
        guard order == nil, let scenePoint else { focus=nil; return }
        let p=board.convert(scenePoint,from:backdrop.superlayer)
        focus=product(at:p)
    }

    private func finishDetail() {
        guard let i=order, !isReturning else { return }
        isReturning=true
        returnElapsed=0
        returnStart=hero.position
        returnTarget=board.convert(products[i].position,to:backdrop)
        returnScale=heroScale
        returnSteam=steam.opacity
        for sparkle in sparkles { sparkle.opacity=0 }
        donePlate.opacity=0
        doneText.opacity=0
    }

    func click(_ scenePoint:CGPoint) {
        guard store != nil else { return }
        let backdropPoint=backdrop.convert(scenePoint,from:backdrop.superlayer)
        if order != nil {
            if donePlate.frame.insetBy(dx:-16,dy:-12).contains(backdropPoint) { finishDetail() }
            return
        }
        let p=board.convert(scenePoint,from:backdrop.superlayer)
        if hypot(p.x-750,p.y-82)<34 || !board.bounds.contains(p) {
            close()
        } else if let i=product(at:p), !isReturning {
            order=i
            focus=nil
            lift[i]=0
            products[i].position=Self.point(i)
            products[i].setAffineTransform(.identity)
            products[i].opacity=0
            isReturning=false
            elapsed=0
            hero.contents=products[i].contents
            heroScale=0.2
            hero.position=board.convert(p,to:backdrop)
            hero.opacity=1
            frame.opacity=0
            spotlight.opacity=0
            title.opacity=0
            steam.opacity=0
            for sparkle in sparkles { sparkle.opacity=0 }
        }
    }

    func advance(_ dt:Double) {
        guard visible else { backdrop.isHidden=true; return }
        reveal=min(1,max(0,reveal+dt*(store == nil ? -6:4)))
        let t=1-pow(1-reveal,3)
        backdrop.isHidden=reveal==0
        backdrop.opacity=Float(t)
        board.position=CGPoint(x:Park.size.width/2,y:Park.size.height/2-14+30*(1-t))
        let scale=(0.89+0.11*t)*min(1.05,1.52*aspect)
        board.setAffineTransform(.init(scaleX:scale/aspect,y:scale))
        for (i,p) in products.enumerated() {
            let goal:Double=focus == i ? 1:0
            lift[i]+=(goal-lift[i])*(1-exp(-dt*15))
            let s=1+0.065*lift[i]
            p.position.y=Self.point(i).y-5*lift[i]
            p.setAffineTransform(.init(scaleX:s,y:s))
        }
        guard let i=order else {
            board.opacity = 1
            hero.opacity=0; frame.opacity=0; spotlight.opacity=0
            title.opacity=0; steam.opacity=0; donePlate.opacity=0; doneText.opacity=0
            for layer in sparkles { layer.opacity=0 }
            return
        }
        if isReturning {
            returnElapsed += dt
            let u=min(1,returnElapsed/0.56)
            let ease=1-pow(1-u,3)
            hero.position=CGPoint(x:returnStart.x+(returnTarget.x-returnStart.x)*ease,
                                  y:returnStart.y+(returnTarget.y-returnStart.y)*ease)
            let targetScaleX=220.0/320*scale/aspect
            let targetScaleY=150.0/224*scale
            hero.setAffineTransform(.init(scaleX:returnScale*(1-ease)+targetScaleX*ease,
                                         y:returnScale*(1-ease)+targetScaleY*ease))
            let fade=Float(1-ease)
            hero.opacity=1
            spotlight.opacity=fade*0.97
            frame.opacity=fade*0.92
            title.opacity=fade
            steam.opacity=returnSteam*fade
            board.opacity=Float(0.10+0.90*ease)
            if u >= 1 {
                products[i].opacity=1
                order=nil
                isReturning=false
                hero.opacity=0
                frame.opacity=0
                spotlight.opacity=0
                title.opacity=0
                steam.opacity=0
                board.opacity=1
            }
            return
        }
        elapsed+=dt
        board.opacity = 0.10
        let center=CGPoint(x:Park.size.width/2,y:Park.size.height/2-28)
        let u=min(1,elapsed/0.72)
        let ease=1-pow(1-u,3)
        heroScale=0.20+1.50*ease
        hero.position=CGPoint(x:center.x,y:center.y-12*ease)
        hero.setAffineTransform(.init(scaleX:heroScale,y:heroScale))
        let entrance=Float(min(1,elapsed*4))
        spotlight.opacity=entrance*0.97
        frame.opacity=entrance*0.92
        let fade=Float(min(1,max(0,(elapsed-0.31)*3.3)))
        title.string=NSAttributedString(
            string:names[i],
            attributes:[.font:NSFont(name:"Songti SC",size:31) ?? NSFont.systemFont(ofSize:31,weight:.semibold),
                        .foregroundColor:NSColor(srgbRed:1,green:0.87,blue:0.66,alpha:1)])
        title.opacity=fade
        donePlate.opacity=fade
        doneText.opacity=fade
        let heat=(elapsed*0.70).truncatingRemainder(dividingBy:1)
        steam.position=CGPoint(x:center.x,y:center.y-160-80*heat)
        steam.setAffineTransform(.init(scaleX:0.70+0.42*heat,y:0.54+0.40*heat))
        steam.opacity=isDrink ? Float(0.90*sin(heat * .pi)):0
        for (i,sparkle) in sparkles.enumerated() {
            let angle=Double(i)*Double.pi/4+elapsed*0.55
            sparkle.position=CGPoint(x:center.x+cos(angle)*(225+5*sin(elapsed*2)),y:center.y-12+sin(angle)*(150+6*cos(elapsed*2)))
            sparkle.opacity=Float(0.60+0.34*sin(elapsed*2.5+Double(i)))
        }
    }
}
