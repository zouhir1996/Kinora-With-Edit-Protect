import AppKit

let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

NSColor(calibratedRed: 0.055, green: 0.090, blue: 0.149, alpha: 1).setFill()
NSBezierPath(rect: NSRect(x: 0, y: 0, width: size, height: size)).fill()

let gold = NSColor(calibratedRed: 0.894, green: 0.761, blue: 0.478, alpha: 1)
gold.setStroke()

let frame = NSBezierPath(
  roundedRect: NSRect(x: 132, y: 132, width: 760, height: 760),
  xRadius: 176,
  yRadius: 176
)
frame.lineWidth = 48
frame.stroke()

let screen = NSBezierPath(
  roundedRect: NSRect(x: 292, y: 430, width: 440, height: 300),
  xRadius: 40,
  yRadius: 40
)
screen.lineWidth = 36
screen.stroke()

let beam = NSBezierPath()
beam.move(to: NSPoint(x: 300, y: 310))
beam.curve(
  to: NSPoint(x: 740, y: 360),
  controlPoint1: NSPoint(x: 430, y: 540),
  controlPoint2: NSPoint(x: 560, y: 200)
)
beam.lineWidth = 42
beam.lineCapStyle = .round
beam.stroke()

NSColor(calibratedRed: 0.886, green: 0.239, blue: 0.239, alpha: 1).setFill()
NSBezierPath(ovalIn: NSRect(x: 668, y: 690, width: 96, height: 96)).fill()

image.unlockFocus()

guard
  let tiff = image.tiffRepresentation,
  let rep = NSBitmapImageRep(data: tiff),
  let png = rep.representation(using: .png, properties: [:])
else {
  fputs("failed to encode icon\n", stderr)
  exit(1)
}

let output = URL(fileURLWithPath: "assets/images/app_icon.png")
try png.write(to: output)
fputs("wrote \(output.path)\n", stderr)
