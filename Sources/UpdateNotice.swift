import AppKit
import SwiftUI

/// Only report the locally running signed bundle version. No downloader,
/// network polling, security-policy changes, or notification permission.
enum UpdateNotice {
    static let seenKey="lastShownReleaseVersion"
    static let releases=URL(string:"https://github.com/ieduer/cat-cursor/releases")!
    static var version:String {
        Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? ""
    }
    private static func components(_ v:String)->[Int]? {
        let parts=v.split(separator:".",omittingEmptySubsequences:false)
        let digits=parts.compactMap{Int($0)}
        guard (2...4).contains(parts.count),digits.count==parts.count,digits.allSatisfy({$0>=0}),
              parts.allSatisfy({!$0.isEmpty && $0.allSatisfy{$0.isASCII && $0.isNumber}}) else{return nil}
        return digits + Array(repeating:0,count:4-digits.count)
    }
    static func shouldShow(current:String,previous:String?)->Bool {
        guard let now=components(current) else{return false}
        guard let previous,let old=components(previous) else{return true}
        return old.lexicographicallyPrecedes(now)
    }
    static func pending(_ defaults:UserDefaults,version:String)->Bool {
        shouldShow(current:version,previous:defaults.string(forKey:seenKey))
    }
    static func markShown(_ defaults:UserDefaults,version:String) {
        if pending(defaults,version:version) {defaults.set(version,forKey:seenKey)}
    }
    static var changes:[String] {
        version=="1.5.4" ? [
            L("Spider has its own menu entry and faster, denser webs."),
            L("Four optional idle toys, with play paused during input."),
            L("Six languages, local custom translations and three themes.")
        ] : [L("See the release notes for changes in this version.")]
    }
}
struct UpdateNoticeView:View {
    let version:String;let changes:[String];let close:()->Void
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Image(systemName:"sparkles").font(.system(size:27,weight:.medium)).foregroundStyle(Color.accentColor)
                VStack(alignment:.leading,spacing:3) {
                    Text(L("What's new")).font(.system(size:21,weight:.semibold))
                    Text("Cat Cursor "+version).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }
            Divider()
            ForEach(changes,id:\.self) { text in
                Label {Text(text).fixedSize(horizontal:false,vertical:true)} icon:{Image(systemName:"checkmark.circle").foregroundStyle(.secondary)}
            }
            Text(L("See release notes for signing and security status. This notice does not download or install software.")).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            HStack {
                Button(L("Release notes")) { NSWorkspace.shared.open(UpdateNotice.releases) }
                Spacer()
                Button(L("Done"),action:close).keyboardShortcut(.defaultAction)
            }
        }.padding(20).frame(width:450).fixedSize(horizontal:false,vertical:true)
    }
}
