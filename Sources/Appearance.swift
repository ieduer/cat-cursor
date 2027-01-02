import AppKit
import SwiftUI

/// A few deliberate, accessible colour schemes, applied consistently to the
/// editor, controls, and its session icon. All panels keep dark readable text.
enum StudioTheme:String,CaseIterable,Identifiable {
    case golden,rose,ocean
    var id:String {rawValue}
    var label:String { L(["golden":"Golden","rose":"Rose yarn","ocean":"Ocean mist"][rawValue]!) }
    var accentHex:String { ["golden":"E5B437","rose":"E89B9F","ocean":"8FC1CF"][rawValue]! }
    var backgroundHex:String { ["golden":"E8E8E8","rose":"F1E2E5","ocean":"E0ECF0"][rawValue]! }
    var cardHex:String { ["golden":"F5F5F3","rose":"FFF6F6","ocean":"F5FBFC"][rawValue]! }
    var iconTop:String { ["golden":"F3CB57","rose":"F5B4BF","ocean":"ABD9E4"][rawValue]! }
    var iconBottom:String { ["golden":"DDA526","rose":"D88193","ocean":"70B1C4"][rawValue]! }
    var controlHex:String { ["golden":"8B5C0B","rose":"9D4057","ocean":"226581"][rawValue]! }
    var controlTint:Color { Color(nsColor:NSColor(hex:controlHex)) }
    var accent:Color {Color(nsColor:NSColor(hex:accentHex))}
    static func contrast(_ first:String,_ second:String)->Double {
        func lum(_ v:String)->Double {
            let n=UInt32(v,radix:16) ?? 0
            let x=[Double(n>>16&255),Double(n>>8&255),Double(n&255)].map { a -> Double in
                let c=a/255;return c<=0.04045 ? c/12.92:pow((c+0.055)/1.055,2.4)
            }
            return 0.2126*x[0]+0.7152*x[1]+0.0722*x[2]
        }
        let x=lum(first),y=lum(second);return (max(x,y)+0.05)/(min(x,y)+0.05)
    }
    var page:Color {Color(nsColor:NSColor(hex:backgroundHex))}
    var card:Color {Color(nsColor:NSColor(hex:cardHex))}
}
private struct StudioThemeKey:EnvironmentKey { static let defaultValue:StudioTheme = .golden }
extension EnvironmentValues { var studioTheme:StudioTheme { get{self[StudioThemeKey.self]} set{self[StudioThemeKey.self]=newValue} } }
