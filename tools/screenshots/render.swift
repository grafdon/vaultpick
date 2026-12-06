// Render the JSON screen from capture.py to a PNG, in JetBrains Mono (the
// Nerd Font or the plain one) from $VAULTPICK_SHOT_FONTS, ~/Library/Fonts or
// /Library/Fonts. macOS only (CoreText).
// usage: swift render.swift IN.json OUT.png
import AppKit
import CoreText
import Foundation

let args = CommandLine.arguments
let data = try! Data(contentsOf: URL(fileURLWithPath: args[1]))
let screen = try! JSONSerialization.jsonObject(with: data) as! [String: Any]
let cols = screen["cols"] as! Int
let rows = screen["rows"] as! Int
let cells = screen["cells"] as! [[[String: Any]]]

func loadFont(_ style: String, _ size: CGFloat) -> CTFont {
    var dirs = [NSHomeDirectory() + "/Library/Fonts", "/Library/Fonts"]
    if let d = ProcessInfo.processInfo.environment["VAULTPICK_SHOT_FONTS"] { dirs.insert(d, at: 0) }
    for dir in dirs {
        for name in ["JetBrainsMonoNerdFont-\(style).ttf", "JetBrainsMono-\(style).ttf"] {
            let path = dir + "/" + name
            guard FileManager.default.fileExists(atPath: path),
                  let descs = CTFontManagerCreateFontDescriptorsFromURL(URL(fileURLWithPath: path) as CFURL)
                    as? [CTFontDescriptor], let desc = descs.first else { continue }
            return CTFontCreateWithFontDescriptor(desc, size, nil)
        }
    }
    FileHandle.standardError.write("JetBrains Mono \(style) not found in \(dirs)\n".data(using: .utf8)!)
    exit(1)
}
let size: CGFloat = 30
let regular = loadFont("Regular", size)
let bold = loadFont("Bold", size)

var glyph = CTFontGetGlyphWithName(regular, "M" as CFString)
var advance = CGSize.zero
CTFontGetAdvancesForGlyphs(regular, .horizontal, &glyph, &advance, 1)
let cw = advance.width
let ascent = CTFontGetAscent(regular), descent = CTFontGetDescent(regular)
let ch = ceil((ascent + descent) * 1.3)
let pad: CGFloat = 56

func hex(_ s: String) -> CGColor {
    var v: UInt64 = 0
    Scanner(string: String(s.dropFirst())).scanHexInt64(&v)
    return CGColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255,
                   blue: CGFloat(v & 255) / 255, alpha: 1)
}
let defaultFg = "#c9d1d9", defaultBg = "#0d1117"
let ansi = ["#2d333b", "#f85149", "#3fb950", "#e3a33b", "#58a6ff", "#bc8cff", "#39c5cf", "#c9d1d9",
            "#6e7681", "#ff7b72", "#56d364", "#e3b341", "#79c0ff", "#d2a8ff", "#56d4dd", "#f0f6fc"]

func color(_ v: Any?, fg: Bool) -> String? {
    if let s = v as? String { return s }
    if let n = v as? Int {
        if n == 0 && fg { return defaultBg }
        if n == 8 && !fg { return "#262c36" }
        if n < 16 { return ansi[n] }
        if n >= 232 { let g = 8 + (n - 232) * 10; return String(format: "#%02x%02x%02x", g, g, g) }
        let i = n - 16, steps = [0, 95, 135, 175, 215, 255]
        return String(format: "#%02x%02x%02x", steps[i / 36], steps[(i / 6) % 6], steps[i % 6])
    }
    return nil
}
func blend(_ a: String, _ b: String, _ t: CGFloat) -> String {
    let ca = hex(a).components!, cb = hex(b).components!
    return String(format: "#%02x%02x%02x", Int((ca[0] * (1 - t) + cb[0] * t) * 255),
                  Int((ca[1] * (1 - t) + cb[1] * t) * 255), Int((ca[2] * (1 - t) + cb[2] * t) * 255))
}

let width = Int(ceil(CGFloat(cols) * cw + pad * 2)), height = Int(ceil(CGFloat(rows) * ch + pad * 2))
let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0))
ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: width, height: height),
                   cornerWidth: 28, cornerHeight: 28, transform: nil))
ctx.setFillColor(hex(defaultBg))
ctx.fillPath()

for (r, row) in cells.enumerated() {
    let y = CGFloat(height) - pad - CGFloat(r + 1) * ch
    for (c, cell) in row.enumerated() {
        let x = pad + CGFloat(c) * cw
        var fg = color(cell["fg"], fg: true) ?? defaultFg
        var bg = color(cell["bg"], fg: false)
        if cell["rev"] as? Bool == true {
            if cell["fg"] is NSNull && cell["bg"] is NSNull {
                fg = defaultFg; bg = "#3d444d"
            } else {
                let f = fg; fg = bg ?? defaultBg; bg = f
            }
        }
        if cell["dim"] as? Bool == true { fg = blend(fg, bg ?? defaultBg, 0.45) }
        if let bg = bg {
            ctx.setFillColor(hex(bg))
            ctx.fill(CGRect(x: x, y: y, width: cw + 0.5, height: ch + 0.5))
        }
        let s = cell["ch"] as! String
        if s == " " { continue }
        let font = cell["bold"] as? Bool == true ? bold : regular
        let scalar = s.unicodeScalars.first!.value
        // Box drawing: draw lines across the whole cell, so there are no gaps.
        if (0x2500...0x257F).contains(scalar) {
            ctx.setStrokeColor(hex(fg)); ctx.setLineWidth(2.2)
            let mx = x + cw / 2, my = y + ch / 2
            var segs: [(CGFloat, CGFloat, CGFloat, CGFloat)] = []
            switch s {
            case "─": segs = [(x, my, x + cw, my)]
            case "│": segs = [(mx, y, mx, y + ch)]
            default: break
            }
            let corners: [String: (CGPoint, CGPoint)] = [
                "╭": (CGPoint(x: mx, y: y), CGPoint(x: x + cw, y: my)),
                "╮": (CGPoint(x: mx, y: y), CGPoint(x: x, y: my)),
                "╰": (CGPoint(x: mx, y: y + ch), CGPoint(x: x + cw, y: my)),
                "╯": (CGPoint(x: mx, y: y + ch), CGPoint(x: x, y: my))]
            if let (a, b) = corners[s] {
                ctx.move(to: a)
                ctx.addArc(tangent1End: CGPoint(x: mx, y: my), tangent2End: b, radius: cw / 2)
                ctx.addLine(to: b)
                ctx.strokePath()
                continue
            }
            if !segs.isEmpty {
                for (x1, y1, x2, y2) in segs { ctx.move(to: CGPoint(x: x1, y: y1)); ctx.addLine(to: CGPoint(x: x2, y: y2)) }
                ctx.strokePath()
                continue
            }
        }
        let attr = NSAttributedString(string: s, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): hex(fg)])
        let line = CTLineCreateWithAttributedString(attr)
        ctx.textPosition = CGPoint(x: x, y: y + (ch - ascent - descent) / 2 + descent)
        CTLineDraw(line, ctx)
    }
}
let image = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
print("\(width)x\(height)")
