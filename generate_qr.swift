// QR local reproducible; Core Image encoding, Vision decoding; no external QR service.
import Foundation
import CoreImage
import AppKit
import Vision
import ImageIO
let destination = "https://jairoch-cmd.github.io/referencias-dorsal-iot/"
let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "qr-referencias-dorsal-iot.png"
let filter = CIFilter(name: "CIQRCodeGenerator")!
filter.setValue(Data(destination.utf8), forKey: "inputMessage")
filter.setValue("H", forKey: "inputCorrectionLevel")
let ci = filter.outputImage!
let modules = Int(ci.extent.width)
let modulePixels = 48
let margin = 4 * modulePixels
let pixels = (modules + 8) * modulePixels
let qr = CIContext(options: [.useSoftwareRenderer: true]).createCGImage(ci, from: ci.extent)!
func context(_ size: Int) -> CGContext {
    return CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}
let canvas = context(pixels)
canvas.setFillColor(CGColor(gray: 1, alpha: 1))
canvas.fill(CGRect(x: 0, y: 0, width: pixels, height: pixels))
canvas.interpolationQuality = .none
canvas.setShouldAntialias(false)
canvas.draw(qr, in: CGRect(x: margin, y: margin, width: modules*modulePixels, height: modules*modulePixels))
let image = canvas.makeImage()!
func decode(_ image: CGImage) throws -> [String] {
    let request = VNDetectBarcodesRequest()
    request.symbologies = [.qr]
    try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
    return (request.results ?? []).compactMap { $0.payloadStringValue }
}
let full = try decode(image)
precondition(full == [destination], "Full-resolution QR did not decode to the expected URL")
let small = context(480)
small.interpolationQuality = .none
small.draw(image, in: CGRect(x: 0, y: 0, width: 480, height: 480))
let reduced = try decode(small.makeImage()!)
precondition(reduced == [destination], "480-pixel QR validation failed")
let bitmap = NSBitmapImageRep(cgImage: image)
bitmap.size = NSSize(width: Double(pixels)*72/300, height: Double(pixels)*72/300)
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output), options: .atomic)
let savedSource = CGImageSourceCreateWithURL(URL(fileURLWithPath: output) as CFURL, nil)!
let saved = try decode(CGImageSourceCreateImageAtIndex(savedSource, 0, nil)!)
precondition(saved == [destination], "Saved PNG verification failed")
let report: [String: Any] = ["url": destination, "pixels": pixels, "dpi": 300, "error_correction": "H", "quiet_zone_added_modules": 4, "full_resolution_decoded": full, "480px_decoded": reduced, "saved_png_decoded": saved, "encoder": "Apple Core Image", "decoder": "Apple Vision"]
let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted,.sortedKeys])
try data.write(to: URL(fileURLWithPath: "qr-verification.json"), options: .atomic)
print(String(data: data, encoding: .utf8)!)
