// Dessine l'icône de l'appli (1024 × 1024) : touches de piano sur fond dégradé.
import AppKit

let taille: CGFloat = 1024
let image = NSImage(size: NSSize(width: taille, height: taille))
image.lockFocus()
let fond = NSBezierPath(roundedRect: NSRect(x: 80, y: 80, width: 864, height: 864), xRadius: 190, yRadius: 190)
NSGradient(starting: NSColor(red: 0.10, green: 0.12, blue: 0.22, alpha: 1),
           ending: NSColor(red: 0.18, green: 0.30, blue: 0.55, alpha: 1))!.draw(in: fond, angle: 90)
// Touches blanches
let largeur: CGFloat = 864 / 7 * 0.82
let gauche: CGFloat = 512 - largeur * 3.5
for i in 0..<7 {
    let rect = NSRect(x: gauche + CGFloat(i) * largeur + 4, y: 210, width: largeur - 8, height: 440)
    let couleur: NSColor = [2, 4].contains(i)
        ? (i == 2 ? NSColor(red: 0.25, green: 0.85, blue: 0.45, alpha: 1) : NSColor(red: 0.30, green: 0.55, blue: 1, alpha: 1))
        : .white
    couleur.setFill()
    NSBezierPath(roundedRect: rect, xRadius: 14, yRadius: 14).fill()
}
// Touches noires
NSColor(white: 0.08, alpha: 1).setFill()
for i in [1, 2, 4, 5, 6] {
    let x = gauche + CGFloat(i) * largeur - largeur * 0.3
    NSBezierPath(roundedRect: NSRect(x: x, y: 390, width: largeur * 0.6, height: 260), xRadius: 8, yRadius: 8).fill()
}
// Barre lumineuse au-dessus des touches
NSColor(red: 1, green: 0.75, blue: 0.2, alpha: 1).setFill()
NSBezierPath(roundedRect: NSRect(x: gauche, y: 690, width: largeur * 7, height: 26), xRadius: 13, yRadius: 13).fill()
image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
