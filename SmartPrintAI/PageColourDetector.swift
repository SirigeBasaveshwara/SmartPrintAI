import SwiftUI
import PDFKit
import AppKit
import CoreGraphics

enum PageColourType: String, CaseIterable, Identifiable {
    case blackAndWhite
    case colour
    case review

    var id: String { rawValue }

    var title: String {
        switch self {
        case .blackAndWhite: return "B&W"
        case .colour: return "Colour"
        case .review: return "Review"
        }
    }
}

struct PageColourResult: Identifiable {
    var id: Int { pageNumber }

    let pageNumber: Int
    let type: PageColourType
    let colourPercentage: Double
    let message: String
}

struct PageColourDetector {

    static func analyze(document: PDFDocument) -> [PageColourResult] {

        var results: [PageColourResult] = []

        for index in 0..<document.pageCount {

            guard let page = document.page(at: index) else {
                continue
            }

            let result = analyzePage(page, number: index + 1)
            results.append(result)
        }

        return results
    }

    private static func analyzePage(
        _ page: PDFPage,
        number: Int
    ) -> PageColourResult {

        let bounds = page.bounds(for: .mediaBox)

        let scale = min(
            600 / max(bounds.width, 1),
            600 / max(bounds.height, 1)
        )

        let width = max(1, Int(bounds.width * scale))
        let height = max(1, Int(bounds.height * scale))

        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel

        var pixels = [UInt8](
            repeating: 255,
            count: height * bytesPerRow
        )

        let rendered = pixels.withUnsafeMutableBytes { buffer -> Bool in

            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                return false
            }

            context.setFillColor(NSColor.white.cgColor)
            context.fill(CGRect(
                x: 0,
                y: 0,
                width: width,
                height: height
            ))

            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: scale, y: -scale)

            page.draw(with: .mediaBox, to: context)

            return true
        }

        guard rendered else {
            return PageColourResult(
                pageNumber: number,
                type: .review,
                colourPercentage: 0,
                message: "Could not analyse page"
            )
        }

        var colouredPixels = 0
        var activeTiles = Set<Int>()

        for y in 0..<height {
            for x in 0..<width {

                let offset = y * bytesPerRow + x * bytesPerPixel

                let red = Int(pixels[offset])
                let green = Int(pixels[offset + 1])
                let blue = Int(pixels[offset + 2])

                let difference = max(
                    red,
                    max(green, blue)
                ) - min(
                    red,
                    min(green, blue)
                )

                if difference > 20 {
                    colouredPixels += 1

                    let tileX = min(7, x * 8 / width)
                    let tileY = min(9, y * 10 / height)

                    activeTiles.insert(tileY * 8 + tileX)
                }
            }
        }

        let totalPixels = width * height

        let percentage = Double(colouredPixels)
            / Double(totalPixels) * 100

        let type: PageColourType
        let message: String

        if percentage <= 0.03 {
            type = .blackAndWhite
            message = "No significant colour detected"
        } else if percentage < 0.50 && activeTiles.count <= 2 {
            type = .review
            message = "Small amount of colour detected"
        } else {
            type = .colour
            message = "Significant colour detected"
        }

        return PageColourResult(
            pageNumber: number,
            type: type,
            colourPercentage: percentage,
            message: message
        )
    }
}
