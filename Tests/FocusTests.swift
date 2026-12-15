import Foundation
struct FocusCase: Decodable { let current: FocusRecord; let candidates: [FocusRecord]; let direction: FocusDirection; let expected: UInt32? }
@main enum FocusTests {
 @MainActor static func main() async throws {
    let cases = try JSONDecoder().decode([FocusCase].self,from:Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1])))
    var assertions = 0
    func check(_ condition: Bool,_ label: String) { precondition(condition,label); assertions += 1 }
    for c in cases { check(DirectionalFocus.nearest(c.current,c.candidates,c.direction)?.id == c.expected,"Lua directional selection parity") }
    let source = FocusRecord(id:1,display:1,frame:Frame(x:100,y:100,w:100,h:100))
    let nearby = FocusRecord(id:2,display:2,frame:Frame(x:210,y:100,w:100,h:100))
    let same = FocusRecord(id:3,display:1,frame:Frame(x:400,y:100,w:100,h:100))
    check(DirectionalFocus.nearest(source,[nearby,same],.right)?.id == 3,"Same-display preference")
    check(DirectionalFocus.nearest(source,[nearby],.right)?.id == 2,"Other visible display fallback")
    let diagonal = FocusRecord(id:4,display:1,frame:Frame(x:210,y:0,w:100,h:100))
    check(DirectionalFocus.nearest(source,[diagonal],.right) == nil,"Touching perpendicular edge is not overlap")
    check(DirectionalFocus.nearest(source,[source],.right) == nil,"Exclude source identity")
    check(DirectionalFocus.nearest(source,[same,FocusRecord(id:5,display:1,frame:same.frame)],.right)?.id == 3,"Exact ties retain order")
    for mode in ["stable","late-loss","never","input-change","cancel","request-fails"] {
        var samples = 0,requests = 0,checks = 0,failed = false
        do {
            try await WindowFocus.confirm(check:{
                checks += 1
                if mode == "input-change" && checks == 5 { throw FactoryError("new user input") }
            },request:{
                requests += 1
                if mode == "request-fails" { throw FactoryError("activation rejected") }
            },focused:{
                samples += 1
                if mode == "never" { return false }
                if mode == "late-loss" { return samples<=2 || samples>=9 }
                return true
            },pause:{ if mode == "cancel" { throw CancellationError() } })
        } catch { failed = true }
        check(failed == !["stable","late-loss"].contains(mode),"focus result is truthful for \(mode)")
        check(requests<=3,"focus restoration never retries without a bound")
        if mode == "stable" { check(samples == 6 && requests == 1,"single focus request must remain foreground for six samples") }
        if mode == "late-loss" { check(samples == 14 && requests == 2,"transient focus success must reset after late transition focus loss") }
        if mode == "never" { check(samples == 25 && requests == 3,"stale/background focus fails with a bounded retry budget") }
        if mode == "input-change" { check(requests == 1 && samples == 2,"new input stops restoration before any retry") }
    }
    print("native focus: \(assertions) assertions passed, including \(cases.count) Lua comparisons")
 }
}
