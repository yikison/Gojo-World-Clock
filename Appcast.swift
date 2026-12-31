import Foundation
import CryptoKit

// swift Appcast.swift KEY DMG CHANGELOG.md Info.plist
let args=CommandLine.arguments
guard args.count==5 else {exit(64)}
func data(_ index:Int)throws->Data {try Data(contentsOf:URL(fileURLWithPath:args[index]))}
let key=try Curve25519.Signing.PrivateKey(rawRepresentation:data(1))
let bytes=try data(2)
let plist=try PropertyListSerialization.propertyList(from:data(4),format:nil) as! [String:Any]
let build=plist["CFBundleVersion"] as! String
let version=plist["CFBundleShortVersionString"] as! String
let filename="Gojo-World-Clock-"+version+"-arm64.dmg"
let notes=String(decoding:try data(3),as:UTF8.self).components(separatedBy:"\n## ")[0].components(separatedBy:"\n")
guard URL(fileURLWithPath:args[2]).lastPathComponent==filename,notes.first?.hasPrefix("## \(version)（\(build)）")==true,
      plist["SUPublicEDKey"] as? String==key.publicKey.rawRepresentation.base64EncodedString(),
      Int(build) != nil,version.range(of:#"^[0-9]+\.[0-9]+\.[0-9]+$"#,options:.regularExpression) != nil else {exit(65)}
let signature=try key.signature(for:bytes)
guard key.publicKey.isValidSignature(signature,for:bytes) else {exit(66)}
let description=notes.dropFirst().joined(separator:"\n").replacingOccurrences(of:"&",with:"&amp;").replacingOccurrences(of:"<",with:"&lt;").replacingOccurrences(of:">",with:"&gt;")
print("""
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel><title>Gojo World Clock</title><item>
<title>Gojo World Clock \(version)</title>
<sparkle:version>\(build)</sparkle:version>
<sparkle:shortVersionString>\(version)</sparkle:shortVersionString>
<sparkle:minimumSystemVersion>15.0</sparkle:minimumSystemVersion>
<description sparkle:format="plain-text">\(description)</description>
<enclosure url="https://github.com/yikison/Gojo-World-Clock/releases/download/v\(version)/\(filename)" length="\(bytes.count)" type="application/octet-stream" sparkle:edSignature="\(signature.base64EncodedString())"/>
</item></channel></rss>
""")
