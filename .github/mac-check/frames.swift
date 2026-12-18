// Reads a screen recording frame by frame and says, for each, how much of the top of the screen (the Watch Now hero)
// is near-white: a white flash between two covers shows as a spike. Usage: swift frames.swift <movie>
import AVFoundation
import CoreGraphics

let url = URL(fileURLWithPath: CommandLine.arguments[1])
let asset = AVURLAsset(url: url)
let generator = AVAssetImageGenerator(asset: asset)
generator.requestedTimeToleranceBefore = .zero
generator.requestedTimeToleranceAfter = .zero
generator.maximumSize = CGSize(width: 120, height: 260)
let duration = CMTimeGetSeconds(asset.duration)
print("== \(url.lastPathComponent) \(String(format: "%.2f", duration)) s")

func whiteShare(_ image: CGImage) -> Double {
    let width = image.width, height = image.height
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    let space = CGColorSpaceCreateDeviceRGB()
    guard let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return -1 }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    // The top 45% of the screen (rows are bottom-up in the context), below the status bar.
    var white = 0, total = 0
    for y in Int(Double(height) * 0.55)..<Int(Double(height) * 0.96) {
        for x in 0..<width {
            let i = (y * width + x) * 4
            total += 1
            if min(pixels[i], pixels[i + 1], pixels[i + 2]) > 235 { white += 1 }
        }
    }
    return total == 0 ? 0 : Double(white) / Double(total)
}

var time = 0.0, last = -1.0, peak = 0.0, peakAt = 0.0
while time < duration {
    if let image = try? generator.copyCGImage(at: CMTime(seconds: time, preferredTimescale: 600), actualTime: nil) {
        let share = whiteShare(image)
        if abs(share - last) > 0.02 { print(String(format: "%.2f s  white %.0f%%", time, share * 100)); last = share }
        if share > peak { peak = share; peakAt = time }
    }
    time += 1.0 / 30
}
print(String(format: "peak white %.0f%% at %.2f s", peak * 100, peakAt))
