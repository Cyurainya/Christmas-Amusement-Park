import Foundation

enum Track {
    // Trace the two hills and the return track hidden by the carousel.
    static let path: [CGPoint] = {
        let knots: [(Double,Double)] = [
            (1128,347),(1072,402),(1010,458),(941,493),(856,503),(795,480),
            (817,437),(850,366),(882,326),(926,304),(966,299),(1008,310),
            (1090,374),(1140,401),(1197,405),(1262,387),(1319,352),(1340,316),
            (1332,292),(1307,278),(1263,274),(1221,282),(1176,306)]
        var samples = [CGPoint]()
        for i in knots.indices {
            func p(_ n:Int)->(Double,Double) { knots[(i+n+knots.count)%knots.count] }
            let a=p(-1), b=p(0), c=p(1), d=p(2)
            for j in 0..<100 {
                let t=Double(j)/100
                func spline(_ a:Double,_ b:Double,_ c:Double,_ d:Double)->Double {
                    let v1=(c-a)*0.5, v2=(d-b)*0.5
                    return b+(c-b)*t*t*(3-2*t)+t*(1-t)*(v1*(1-t)-v2*t)
                }
                samples.append(.init(x:spline(a.0,b.0,c.0,d.0),y:spline(a.1,b.1,c.1,d.1)))
            }
        }
        // Uniform distance samples keep all couplers together on steep sections.
        var points=[samples[0]], offset=0.0
        for (a,b) in zip(samples,samples.dropFirst()+[samples[0]]) {
            let dx=b.x-a.x,dy=b.y-a.y,length=hypot(dx,dy)
            offset += length
            if offset>=1 {
                offset-=1
                points.append(.init(x:b.x-dx*offset/length,y:b.y-dy*offset/length))
            }
        }
        return points
    }()
    static func point(_ distance:Double) -> CGPoint {
        let count=path.count
        let a=(Int(floor(distance))%count+count)%count
        let b=(a+1)%count
        let u=distance-floor(distance)
        return CGPoint(x:path[a].x+(path[b].x-path[a].x)*u, y:path[a].y+(path[b].y-path[a].y)*u)
    }
    static func hit(_ p: CGPoint) -> Bool {
        // Use a forgiving rail-width target. The painted rails are thin at
        // desktop scale, so a user can click the track beside the train.
        guard (758...1375).contains(p.x), (205...520).contains(p.y) else { return false }
        let nearest = stride(from: 0, to: path.count, by: 3).map { index in
            hypot(Double(path[index].x - p.x), Double(path[index].y - p.y))
        }.min() ?? .infinity
        return nearest < 58
    }
}
