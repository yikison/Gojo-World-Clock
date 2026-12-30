import Foundation
import CryptoKit

// swift Sign.swift private-key-path [version build package.dmg]
let args = CommandLine.arguments
let path = args[1]
let key: Curve25519.Signing.PrivateKey
if args.count == 2 {
    key = Curve25519.Signing.PrivateKey()
    try key.rawRepresentation.write(to: URL(fileURLWithPath:path), options:.withoutOverwriting)
    try FileManager.default.setAttributes([.posixPermissions:0o600], ofItemAtPath:path)
    print(key.publicKey.rawRepresentation.base64EncodedString())
} else {
    key = try .init(rawRepresentation: Data(contentsOf:URL(fileURLWithPath:path)))
    let file = URL(fileURLWithPath:args[4])
    let bytes = try Data(contentsOf:file,options:.mappedIfSafe)
    let fields = [file.lastPathComponent,args[2],args[3],String(bytes.count),Data(SHA256.hash(data:bytes)).base64EncodedString()]
    let payload = Data(fields.joined(separator:"\n").utf8)
    let signature = try key.signature(for:payload)
    print(payload.base64EncodedString()+"."+signature.base64EncodedString())
}
